//  NeuroLaudo — encaixa dois volumes do mesmo paciente: a rotação e o deslocamento que levam cada ponto de um exame ao mesmo ponto do outro.
//
//  É o que o MPR lado a lado usa para manter os dois exames no mesmo lugar e na mesma inclinação. O osso e o encéfalo não mudam de forma de
//  um exame para o outro; a lesão, o contraste e a cirurgia mudam, e por isso os pontos que não combinam pesam pouco.

import Foundation

/// Um volume reduzido: cada célula é a média de alguns pontos da imagem.
struct CoarseVolume: Sendable {
    var columns: Int
    var rows: Int
    var slices: Int
    /// O centro da primeira célula, e o caminho de uma célula à seguinte ao longo das linhas, das colunas e dos cortes, em mm do paciente.
    var origin: Vec3
    var steps: [Vec3]
    var values: [Float]

    var count: Int { columns * rows * slices }

    func point(_ x: Int, _ y: Int, _ z: Int) -> Vec3 {
        origin + steps[0] * Double(x) + steps[1] * Double(y) + steps[2] * Double(z)
    }

    /// Com metade das células em cada sentido que ainda as tem.
    func halved() -> CoarseVolume {
        let by = [columns, rows, slices].map { $0 >= 8 ? 2 : 1 }
        let nx = columns / by[0], ny = rows / by[1], nz = slices / by[2]
        var out = [Float](repeating: 0, count: nx * ny * nz)
        let share = 1 / Float(by[0] * by[1] * by[2])
        for z in 0..<nz {
            for y in 0..<ny {
                for x in 0..<nx {
                    var sum: Float = 0
                    for c in 0..<by[2] {
                        for b in 0..<by[1] {
                            let from = ((z * by[2] + c) * rows + y * by[1] + b) * columns + x * by[0]
                            for a in 0..<by[0] { sum += values[from + a] }
                        }
                    }
                    out[(z * ny + y) * nx + x] = sum * share
                }
            }
        }
        var start = origin
        for axis in 0..<3 { start = start + steps[axis] * (Double(by[axis] - 1) / 2) }
        return CoarseVolume(columns: nx, rows: ny, slices: nz, origin: start, steps: (0..<3).map { steps[$0] * Double(by[$0]) }, values: out)
    }
}

/// Junta os cortes de uma série, na ordem em que estão no espaço, em um `CoarseVolume`.
struct CoarseVolumeBuilder {
    /// Lado procurado de uma célula, em mm.
    static let cellMM = 3.0
    private let blockX: Int, blockY: Int, blockZ: Int
    private let columns: Int, rows: Int, width: Int
    private var sum: [Float]
    private var inside = 0
    private var volume: CoarseVolume

    /// `step`: de um corte ao seguinte. `nil` se a imagem é pequena demais.
    init?(width: Int, height: Int, columnSpacing: Double, rowSpacing: Double, position: Vec3, rowDirection: Vec3, columnDirection: Vec3, step: Vec3) {
        guard columnSpacing > 0, rowSpacing > 0, step.length > 0 else { return nil }
        func block(_ spacing: Double) -> Int { max(1, Int((Self.cellMM / spacing).rounded())) }
        blockX = block(columnSpacing); blockY = block(rowSpacing); blockZ = block(step.length)
        columns = width / blockX; rows = height / blockY; self.width = width
        guard columns >= 8, rows >= 8 else { return nil }
        sum = [Float](repeating: 0, count: columns * rows)
        let along = rowDirection * columnSpacing, down = columnDirection * rowSpacing
        let origin = position + along * (Double(blockX - 1) / 2) + down * (Double(blockY - 1) / 2) + step * (Double(blockZ - 1) / 2)
        volume = CoarseVolume(columns: columns, rows: rows, slices: 0, origin: origin,
                              steps: [along * Double(blockX), down * Double(blockY), step * Double(blockZ)], values: [])
    }

    mutating func add(_ pixels: [Float]) {
        guard pixels.count >= width * rows * blockY else { return }
        let share = 1 / Float(blockX * blockY * blockZ)
        pixels.withUnsafeBufferPointer { pixels in
            sum.withUnsafeMutableBufferPointer { sum in
                for y in 0..<(rows * blockY) {
                    let to = y / blockY * columns
                    var from = y * width
                    for x in 0..<columns {
                        var part: Float = 0
                        for _ in 0..<blockX { part += pixels[from]; from += 1 }
                        sum[to + x] += part * share
                    }
                }
            }
        }
        inside += 1
        guard inside == blockZ else { return }
        volume.values.append(contentsOf: sum)
        volume.slices += 1
        inside = 0
        for i in sum.indices { sum[i] = 0 }
    }

    /// Os cortes que sobram no fim, menos que uma célula, ficam de fora.
    var result: CoarseVolume? { volume.slices >= 4 ? volume : nil }
}

/// Leva um ponto de um exame ao mesmo ponto do outro.
struct RigidMove: Equatable, Sendable {
    /// Por linhas.
    var rotation: [Vec3]
    /// O ponto em torno do qual se gira, e aonde ele vai.
    var center: Vec3
    var target: Vec3

    static func shift(_ center: Vec3, to target: Vec3) -> RigidMove {
        RigidMove(rotation: [Vec3(x: 1, y: 0, z: 0), Vec3(x: 0, y: 1, z: 0), Vec3(x: 0, y: 0, z: 1)], center: center, target: target)
    }

    func turn(_ v: Vec3) -> Vec3 { Vec3(x: rotation[0].dot(v), y: rotation[1].dot(v), z: rotation[2].dot(v)) }
    func apply(_ p: Vec3) -> Vec3 { turn(p - center) + target }

    /// O caminho de volta.
    var inverse: RigidMove {
        let r = rotation
        return RigidMove(rotation: [Vec3(x: r[0].x, y: r[1].x, z: r[2].x), Vec3(x: r[0].y, y: r[1].y, z: r[2].y), Vec3(x: r[0].z, y: r[1].z, z: r[2].z)],
                         center: target, target: center)
    }

    /// Gira mais `w` (radianos, em torno do eixo `w`) em torno de onde o centro está, e desloca `t`.
    func moved(turn w: Vec3, shift t: Vec3) -> RigidMove {
        let angle = w.length
        guard angle > 1e-12 else { return RigidMove(rotation: rotation, center: center, target: target + t) }
        let k = w * (1 / angle), c = cos(angle), s = sin(angle)
        func rotate(_ v: Vec3) -> Vec3 { v * c + k.cross(v) * s + k * (k.dot(v) * (1 - c)) }
        let r = rotation
        let x = rotate(Vec3(x: r[0].x, y: r[1].x, z: r[2].x)), y = rotate(Vec3(x: r[0].y, y: r[1].y, z: r[2].y))
        let z = rotate(Vec3(x: r[0].z, y: r[1].z, z: r[2].z))
        return RigidMove(rotation: [Vec3(x: x.x, y: y.x, z: z.x), Vec3(x: x.y, y: y.y, z: z.y), Vec3(x: x.z, y: y.z, z: z.z)],
                         center: center, target: target + t)
    }

    /// Quantos graus se girou.
    var degrees: Double { acos(min(1, max(-1, (rotation[0].x + rotation[1].y + rotation[2].z - 1) / 2))) * 180 / .pi }
}

struct RigidFit: Equatable, Sendable {
    var move: RigidMove
    /// Semelhança entre os dois volumes encaixados, de -1 a 1. Alta não quer dizer certo: dois pescoços se parecem em qualquer altura.
    var score: Double
    /// Que parte da cabeça, pedaço por pedaço, confirma o encaixe.
    var agreement: Double

    /// Sem dúvida. Nos exames reais públicos em que se mediu, os encaixes errados ficaram todos abaixo disto (`docs/ANALISE-PLANTAO.md`).
    /// `isMixed`: T1 com contraste em um exame e sem ele no outro. Cada pedaço da cabeça se parece menos, mesmo no lugar certo.
    func isCertain(isMixed: Bool = false) -> Bool { agreement >= (isMixed ? 0.55 : 0.6) }
}

enum RigidMatch {
    /// Do alto da cabeça até aqui, em mm, é encéfalo; para baixo, a mandíbula e o pescoço mexem.
    static let headMM = 145.0

    /// Os pontos do exame atual usados no encaixe, com o valor de cada um.
    struct Cloud: Sendable {
        var points: [Vec3]
        var values: [Float]
        var center: Vec3
        var top: Double
        /// O espaço que eles ocupam, em mm³.
        var size: Double
    }

    /// O ar, em UH. Fora do círculo da imagem, alguns tomógrafos preenchem com -2000 ou menos: a borda dele, que não anda com a cabeça, prenderia o
    /// encaixe. Na RM não há valores tão baixos.
    private static let air: Float = -1000

    /// Os valores entre 0 e 1, sem os extremos.
    static func scaled(_ volume: CoarseVolume) -> CoarseVolume? {
        let sorted = volume.values.filter(\.isFinite).sorted()
        guard sorted.count >= 500 else { return nil }
        let low = max(sorted[sorted.count / 100], air), high = sorted[sorted.count - 1 - sorted.count / 200]
        guard high > low else { return nil }
        var out = volume
        for i in out.values.indices {
            let value = volume.values[i]
            out.values[i] = value.isFinite ? min(max((value - low) / (high - low), 0), 1) : 0
        }
        return out
    }

    /// A cabeça: as células com sinal e as vizinhas delas, do alto até `headMM`.
    static func cloud(_ volume: CoarseVolume, threshold: Float = 0.12) -> Cloud? {
        let nx = volume.columns, ny = volume.rows, nz = volume.slices
        var tops: [Double] = []
        for z in 0..<nz { for y in 0..<ny { for x in 0..<nx where volume.values[(z * ny + y) * nx + x] > threshold { tops.append(volume.point(x, y, z).z) } } }
        guard tops.count >= 200 else { return nil }
        tops.sort()
        let top = tops[tops.count - 1 - tops.count / 200], floor = top - headMM
        var cloud = Cloud(points: [], values: [], center: Vec3(x: 0, y: 0, z: 0), top: top, size: 0)
        var sum = Vec3(x: 0, y: 0, z: 0), count = 0.0
        for z in 0..<nz {
            for y in 0..<ny {
                for x in 0..<nx {
                    let i = (z * ny + y) * nx + x
                    let near = volume.values[i] > threshold || (x > 0 && volume.values[i - 1] > threshold) || (x + 1 < nx && volume.values[i + 1] > threshold)
                        || (y > 0 && volume.values[i - nx] > threshold) || (y + 1 < ny && volume.values[i + nx] > threshold)
                    guard near else { continue }
                    let point = volume.point(x, y, z)
                    guard point.z >= floor else { continue }
                    cloud.points.append(point); cloud.values.append(volume.values[i])
                    if volume.values[i] > threshold { sum = sum + point; count += 1 }
                }
            }
        }
        guard count > 100 else { return nil }
        cloud.center = sum * (1 / count)
        cloud.size = Double(cloud.points.count) * abs(volume.steps[0].dot(volume.steps[1].cross(volume.steps[2])))
        return cloud
    }

    /// Um volume pronto para ser lido em qualquer ponto do paciente.
    private struct Sampler {
        let volume: CoarseVolume
        let inverse: [Vec3]
        /// O tamanho da cabeça neste exame, em mm³.
        let size: Double

        init(_ volume: CoarseVolume, size: Double) {
            self.volume = volume
            self.size = size
            // Com o gantry inclinado o passo entre os cortes não é perpendicular a eles: a inversa é a do paralelepípedo, e não a de um cubo.
            let s = volume.steps, share = 1 / s[0].dot(s[1].cross(s[2]))
            inverse = [s[1].cross(s[2]) * share, s[2].cross(s[0]) * share, s[0].cross(s[1]) * share]
        }
    }

    /// Correlação entre os pontos e o que o outro exame mostra onde `move` os põe; quantos caem dentro dele, e quantos são.
    private static func correlation(_ cloud: Cloud, _ other: Sampler, _ move: RigidMove, every stride: Int = 1) -> (value: Double, inside: Double, all: Double) {
        var n = 0.0, a = 0.0, b = 0.0, aa = 0.0, bb = 0.0, ab = 0.0, all = 0
        visit(cloud, other, move, every: stride) { value, sample, _, _, _ in
            let x = Double(value), y = Double(sample)
            n += 1; a += x; b += y; aa += x * x; bb += y * y; ab += x * y
        } total: { all = $0 }
        guard n > 1 else { return (-1, 0, Double(all)) }
        let va = aa - a * a / n, vb = bb - b * b / n
        guard va > 1e-9, vb > 1e-9 else { return (-1, n, Double(all)) }
        return ((ab - a * b / n) / (va * vb).squareRoot(), n, Double(all))
    }

    /// Semelhança dos dois exames encaixados por `move`. Um pode mostrar só uma parte do outro: conta quanto do menor deles está à vista, e com
    /// menos de um terço não vale.
    private static func likeness(_ cloud: Cloud, _ other: Sampler, _ move: RigidMove, every stride: Int = 1) -> Double {
        let found = correlation(cloud, other, move, every: stride), whole = found.all * min(1, other.size / cloud.size)
        guard found.all > 0, found.inside >= 0.35 * whole, found.value > -1 else { return -1 }
        return found.value * min(1, found.inside / (0.8 * whole))
    }

    /// A segunda conferência. Cada pedaço da cabeça procura sozinho, até 12 mm em volta, onde o outro exame mais se parece com ele. Com o
    /// encaixe certo, quase todos ficam onde estão; com ele errado, ou em uma parte que dobra, cada um vai para um lado. De 0 a 1.
    private static func agreement(_ cloud: Cloud, _ other: Sampler, _ move: RigidMove) -> Double {
        let side = 40.0, gap = 4.0, reach = 3
        var pieces: [Int: Cloud] = [:]
        for (point, value) in zip(cloud.points, cloud.values) {
            let p = (point - cloud.center) * (1 / side)
            let key = Int(p.x.rounded()) + 8 + 16 * (Int(p.y.rounded()) + 8) + 256 * (Int(p.z.rounded()) + 8)
            pieces[key, default: Cloud(points: [], values: [], center: cloud.center, top: cloud.top, size: 0)].points.append(point)
            pieces[key]?.values.append(value)
        }
        var agree = 0.0, all = 0.0
        for piece in pieces.values where piece.points.count >= 80 {
            let count = Float(piece.values.count), mean = piece.values.reduce(0, +) / count
            // Um pedaço liso fica bem em qualquer lugar: não diz nada.
            guard piece.values.reduce(0, { $0 + ($1 - mean) * ($1 - mean) }) / count > 0.004 else { continue }
            let here = correlation(piece, other, move)
            guard here.inside >= 0.6 * here.all else { continue }
            var best = (score: here.value, far: 0)
            for z in -reach...reach {
                for y in -reach...reach {
                    for x in -reach...reach {
                        let way = Vec3(x: Double(x) * gap, y: Double(y) * gap, z: Double(z) * gap)
                        let found = correlation(piece, other, RigidMove(rotation: move.rotation, center: move.center, target: move.target + way))
                        guard found.inside >= 0.6 * found.all, found.value > best.score else { continue }
                        best = (found.value, max(abs(x), abs(y), abs(z)))
                    }
                }
            }
            all += here.all
            if best.far <= 1, best.score >= 0.4 { agree += here.all }
        }
        return all > 0 ? agree / all : 0
    }

    /// Para cada ponto que cai dentro do outro exame: o valor dele, o do outro exame ali, a variação deste por mm e a distância ao centro.
    @inline(__always)
    private static func visit(_ cloud: Cloud, _ other: Sampler, _ move: RigidMove, every stride: Int,
                              _ body: (Float, Float, Vec3, Vec3, Int) -> Void, total: (Int) -> Void) {
        let nx = other.volume.columns, ny = other.volume.rows, nz = other.volume.slices
        // Do ponto do exame atual direto à célula do outro.
        let u = (0..<3).map { axis -> Vec3 in
            let g = other.inverse[axis], r = move.rotation
            return Vec3(x: r[0].x * g.x + r[1].x * g.y + r[2].x * g.z, y: r[0].y * g.x + r[1].y * g.y + r[2].y * g.z, z: r[0].z * g.x + r[1].z * g.y + r[2].z * g.z)
        }
        let start = (0..<3).map { (move.target - other.volume.origin).dot(other.inverse[$0]) }
        let (ux, uy, uz) = (u[0], u[1], u[2]), (sx, sy, sz) = (start[0], start[1], start[2])
        let (gx, gy, gz) = (other.inverse[0], other.inverse[1], other.inverse[2])
        var all = 0
        cloud.points.withUnsafeBufferPointer { points in cloud.values.withUnsafeBufferPointer { values in
        other.volume.values.withUnsafeBufferPointer { cells in
            var i = 0
            while i < points.count {
                defer { i += stride }
                all += 1
                let p = points[i] - move.center
                let x = ux.dot(p) + sx, y = uy.dot(p) + sy, z = uz.dot(p) + sz
                guard x >= 0, y >= 0, z >= 0, x <= Double(nx - 1), y <= Double(ny - 1), z <= Double(nz - 1) else { continue }
                let cx = min(Int(x), nx - 2), cy = min(Int(y), ny - 2), cz = min(Int(z), nz - 2)
                let fx = Float(x - Double(cx)), fy = Float(y - Double(cy)), fz = Float(z - Double(cz))
                let at = (cz * ny + cy) * nx + cx, up = at + nx * ny
                let c000 = cells[at], c100 = cells[at + 1], c010 = cells[at + nx], c110 = cells[at + nx + 1]
                let c001 = cells[up], c101 = cells[up + 1], c011 = cells[up + nx], c111 = cells[up + nx + 1]
                let x00 = c000 + (c100 - c000) * fx, x10 = c010 + (c110 - c010) * fx
                let x01 = c001 + (c101 - c001) * fx, x11 = c011 + (c111 - c011) * fx
                let y0 = x00 + (x10 - x00) * fy, y1 = x01 + (x11 - x01) * fy
                let dx0 = (c100 - c000) * (1 - fy) + (c110 - c010) * fy, dx1 = (c101 - c001) * (1 - fy) + (c111 - c011) * fy
                let dx = Double(dx0 + (dx1 - dx0) * fz), dy = Double((x10 - x00) * (1 - fz) + (x11 - x01) * fz), dz = Double(y1 - y0)
                body(values[i], y0 + (y1 - y0) * fz, gx * dx + gy * dy + gz * dz, move.turn(p), i)
            }
        } } }
        total(all)
    }

    /// Melhora `start` passo a passo, com os pontos que não combinam pesando pouco.
    private static func refined(_ cloud: Cloud, _ other: Sampler, from start: RigidMove, steps: Int, every stride: Int = 1, stop: Double = 0.01) -> RigidMove {
        var move = start, spread = 0.0
        for step in 0..<steps {
            var h = [Double](repeating: 0, count: 64), g = [Double](repeating: 0, count: 8)
            var n = 0.0, a = 0.0, b = 0.0, aa = 0.0, ab = 0.0
            visit(cloud, other, move, every: stride) { value, sample, _, _, _ in
                let x = Double(sample), y = Double(value)
                n += 1; a += x; b += y; aa += x * x; ab += x * y
            } total: { _ in }
            guard n > 50, aa - a * a / n > 1e-9 else { return move }
            let gain = max((ab - a * b / n) / (aa - a * a / n), 0.05), base = (b - gain * a) / n
            if step % 3 == 0 {
                var errors: [Double] = []
                visit(cloud, other, move, every: stride * 7) { value, sample, _, _, _ in errors.append(abs(gain * Double(sample) + base - Double(value))) } total: { _ in }
                errors.sort()
                spread = max(errors.isEmpty ? 0.1 : errors[errors.count / 2] * 1.4826, 0.02)
            }
            let limit = 4.685 * spread
            h.withUnsafeMutableBufferPointer { h in g.withUnsafeMutableBufferPointer { g in
                visit(cloud, other, move, every: stride) { value, sample, slope, arm, _ in
                    let error = gain * Double(sample) + base - Double(value), part = error / limit
                    guard abs(part) < 1 else { return }
                    let weight = (1 - part * part) * (1 - part * part)
                    let s = slope * gain, w = arm.cross(s)
                    let j = (w.x, w.y, w.z, s.x, s.y, s.z, Double(sample), 1.0)
                    withUnsafeBytes(of: j) { raw in
                        let j = raw.bindMemory(to: Double.self)
                        for r in 0..<8 {
                            let wr = weight * j[r]
                            g[r] -= wr * error
                            for c in r..<8 { h[r * 8 + c] += wr * j[c] }
                        }
                    }
                } total: { _ in }
            } }
            for r in 0..<8 { for c in 0..<r { h[r * 8 + c] = h[c * 8 + r] }; h[r * 9] *= 1.0001 }
            guard let d = solve(h, g) else { return move }
            var w = Vec3(x: d[0], y: d[1], z: d[2]), t = Vec3(x: d[3], y: d[4], z: d[5])
            // Um passo grande demais sai de perto de onde a conta vale.
            let size = max(w.length / 0.12, t.length / 8)
            if size > 1 { w = w * (1 / size); t = t * (1 / size) }
            move = move.moved(turn: w, shift: t)
            if w.length * 80 + t.length < stop { break }
        }
        return move
    }

    /// Resolve um sistema de 8 equações por eliminação.
    private static func solve(_ matrix: [Double], _ right: [Double]) -> [Double]? {
        let n = right.count
        var m = matrix, v = right
        for c in 0..<n {
            guard let p = (c..<n).max(by: { abs(m[$0 * n + c]) < abs(m[$1 * n + c]) }), abs(m[p * n + c]) > 1e-12 else { return nil }
            if p != c { for k in 0..<n { m.swapAt(p * n + k, c * n + k) }; v.swapAt(p, c) }
            for r in (c + 1)..<n {
                let f = m[r * n + c] / m[c * n + c]
                guard f != 0 else { continue }
                for k in c..<n { m[r * n + k] -= f * m[c * n + k] }
                v[r] -= f * v[c]
            }
        }
        var x = [Double](repeating: 0, count: n)
        for r in stride(from: n - 1, through: 0, by: -1) {
            var s = v[r]
            for k in (r + 1)..<n { s -= m[r * n + k] * x[k] }
            x[r] = s / m[r * n + r]
        }
        return x
    }

    /// O encaixe do exame atual no anterior. `nil`: não deu para encaixar.
    static func fit(from current: CoarseVolume, to prior: CoarseVolume) -> RigidFit? {
        guard let own = scaled(current), let other = scaled(prior), let fine = cloud(own), let target = cloud(other) else { return nil }
        let middle = own.halved(), middleOther = other.halved()
        guard let medium = cloud(middle) else { return nil }
        let fineOther = Sampler(other, size: target.size), mediumOther = Sampler(middleOther, size: target.size)
        // Em um bloco fino, as células grandes não deixariam o que comparar.
        var rough = medium, roughOther = mediumOther
        if min(middle.slices, middle.rows, middle.columns, middleOther.slices, middleOther.rows, middleOther.columns) >= 14,
           let wide = cloud(middle.halved()) { rough = wide; roughOther = Sampler(middleOther.halved(), size: target.size) }
        // A cabeça pode estar mais alta, mais baixa, mais à frente ou mais fletida: tudo isso é tentado, com poucas células. Parte-se do alto
        // da cabeça e, como um bloco pode não o mostrar, também do meio do que se vê.
        var starts = [Vec3(x: target.center.x, y: target.center.y, z: target.top + fine.center.z - fine.top)]
        if abs(starts[0].z - target.center.z) > 12 { starts.append(target.center) }
        var tried: [(move: RigidMove, score: Double)] = []
        let thin = max(1, rough.points.count / 4000)
        for start in starts {
            for pitch in stride(from: -30.0, through: 30, by: 10) {
                let turn = Vec3(x: pitch * .pi / 180, y: 0, z: 0)
                for z in stride(from: -72.0, through: 72, by: 12) {
                    for y in stride(from: -24.0, through: 24, by: 12) {
                        for x in [-12.0, 0, 12] {
                            let move = RigidMove.shift(fine.center, to: start + Vec3(x: x, y: y, z: z)).moved(turn: turn, shift: Vec3(x: 0, y: 0, z: 0))
                            tried.append((move, likeness(rough, roughOther, move, every: thin)))
                        }
                    }
                }
            }
        }
        tried.sort { $0.score > $1.score }
        var chosen: [RigidMove] = []
        for one in tried where one.score > 0 {
            guard !chosen.contains(where: { ($0.target - one.move.target).length < 15 && ($0.rotation[1] - one.move.rotation[1]).length < 0.2 }) else { continue }
            chosen.append(one.move)
            if chosen.count == 8 { break }
        }
        let few = max(1, medium.points.count / 15_000)
        var better = chosen.map { one -> (move: RigidMove, score: Double) in
            let near = refined(rough, roughOther, from: one, steps: 12, every: thin)
            let move = refined(medium, mediumOther, from: near, steps: 12, every: few)
            return (move, likeness(medium, mediumOther, move, every: few))
        }
        better.sort { $0.score > $1.score }
        // Os que chegaram ao mesmo lugar são um só.
        let corners = [Vec3(x: 60, y: 0, z: 0), Vec3(x: 0, y: 60, z: 0), Vec3(x: 0, y: 0, z: 60)].map { fine.center + $0 }
        func apart(_ a: RigidMove, _ b: RigidMove) -> Double { corners.map { (a.apply($0) - b.apply($0)).length }.max() ?? 0 }
        var places: [(move: RigidMove, score: Double)] = []
        for one in better where one.score > 0 && !places.contains(where: { apart($0.move, one.move) < 8 }) { places.append(one) }
        guard let first = places.first else { return nil }
        // Quem decide entre os que quase empatam são as células pequenas.
        let stride = max(1, fine.points.count / 60_000)
        places = places.filter { $0.score > first.score - 0.15 }.prefix(3).map { one in
            let move = refined(fine, fineOther, from: one.move, steps: 20, every: stride)
            return (move, likeness(fine, fineOther, move, every: stride))
        } + places.filter { $0.score <= first.score - 0.15 }
        places.sort { $0.score > $1.score }
        // Com as células médias grandes demais, um pedaço não teria pontos que bastassem.
        let best = places[0], isCoarse = middle.steps.contains { $0.length > 8 }
        return RigidFit(move: best.move, score: best.score, agreement: isCoarse ? agreement(fine, fineOther, best.move) : agreement(medium, mediumOther, best.move))
    }
}
