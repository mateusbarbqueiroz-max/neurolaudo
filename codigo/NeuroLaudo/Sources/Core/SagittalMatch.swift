//  NeuroLaudo — quanto um exame da coluna está deslocado em relação a outro do mesmo paciente, nas três direções.
//
//  A mesa para em lugares diferentes a cada exame. Nos axiais, as vértebras vizinhas se parecem e o conteúdo engana; no sagital a curva da
//  coluna, os discos e o sacro só coincidem em uma posição. Os cortes do meio dos dois sagitais viram um mapa cada um, e a melhor
//  sobreposição dos mapas dá o deslocamento. As medidas em exames de verdade estão em docs/ANALISE-PLANTAO.md.

import Foundation

/// Um corte sagital em uma grade de `cellMM`, com o contraste nivelado pela vizinhança.
struct SagittalMap: Sendable {
    static let cellMM = 3.0
    /// O raio da vizinhança que nivela o contraste, em células (12 mm): apaga a gordura e a bobina e deixa os discos.
    private static let sigma = 4.0

    /// O meio do corte, da direita para a esquerda do paciente (x), e quanto ele anda para o lado a cada mm para trás e para cima.
    private var side: (middle: Vec3, back: Double, up: Double)
    /// A altura da primeira linha e a posição da primeira coluna: as linhas sobem (z), as colunas vão para trás (y).
    var bottom: Double
    var front: Double
    var rows: Int
    var columns: Int
    /// Fora do campo da imagem, zero.
    var cells: [Float]
    /// Quantas células estão dentro do campo.
    var area: Int

    init?(_ slice: PlacedSlice, isCT: Bool) {
        let first = slice.header, o = first.orientation
        guard let position = first.position, let middle = first.center, let down = first.rowSpacingMM, let across = first.columnSpacingMM,
              first.plane == .sagittal, slice.pixels.count == first.rows * first.columns else { return nil }
        // Quanto y e z mudam de uma coluna para a outra e de uma linha para a outra.
        let (cy, cz, ry, rz) = (o[1] * across, o[2] * across, o[4] * down, o[5] * down), det = cy * rz - ry * cz
        guard abs(det) > 1e-6 else { return nil }
        // Os quatro cantos da imagem: até onde ela vai para a frente, para trás, para baixo e para cima.
        let (width, height) = (Double(first.columns - 1), Double(first.rows - 1))
        let ys: [Double] = [0, width * cy, height * ry, width * cy + height * ry].map { (step: Double) -> Double in position.y + step }
        let zs: [Double] = [0, width * cz, height * rz, width * cz + height * rz].map { (step: Double) -> Double in position.z + step }
        guard let front = ys.min(), let back = ys.max(), let bottom = zs.min(), let top = zs.max(),
              (back - front).isFinite, (top - bottom).isFinite, back - front < 1200, top - bottom < 1200 else { return nil }
        (self.front, self.bottom) = (front, bottom)
        let normal = Vec3(x: o[0], y: o[1], z: o[2]).cross(Vec3(x: o[3], y: o[4], z: o[5]))
        guard abs(normal.x) > 0.5 else { return nil }
        side = (middle, -normal.y / normal.x, -normal.z / normal.x)
        columns = Int((back - front) / Self.cellMM)
        rows = Int((top - bottom) / Self.cellMM)
        guard columns >= 10, rows >= 10 else { return nil }
        var values = [Float](repeating: 0, count: rows * columns), inside = [Float](repeating: 0, count: rows * columns)
        for row in 0..<rows {
            for column in 0..<columns {
                var sum: Float = 0, count: Float = 0
                // A média de 3 x 3 pontos da célula.
                for a in 0..<3 {
                    let z = bottom + (Double(row) + (Double(a) + 0.5) / 3) * Self.cellMM - position.z
                    for b in 0..<3 {
                        let y = front + (Double(column) + (Double(b) + 0.5) / 3) * Self.cellMM - position.y
                        let i = Int(((y * rz - z * ry) / det).rounded()), j = Int(((z * cy - y * cz) / det).rounded())
                        guard i >= 0, j >= 0, i < first.columns, j < first.rows else { continue }
                        let value = slice.pixels[j * first.columns + i]
                        sum += isCT ? min(max(value, -100), 400) + 100 : max(value, 0)
                        count += 1
                    }
                }
                if count > 0 { (values[row * columns + column], inside[row * columns + column]) = (sum / count, 1) }
            }
        }
        area = inside.reduce(0) { $0 + Int($1) }
        cells = Self.leveled(values, inside: inside, rows: rows, columns: columns, faint: isCT ? 0 : 0.06)
        guard cells.contains(where: { $0 != 0 }) else { return nil }
    }

    /// A média de cortes vizinhos da mesma série, no lugar do que está no meio deles: menos ruído.
    static func mean(_ maps: ArraySlice<SagittalMap>) -> SagittalMap? {
        guard var result = maps.isEmpty ? nil : maps[maps.startIndex + maps.count / 2] else { return nil }
        for map in maps where map.rows != result.rows || map.columns != result.columns { return result }
        for index in result.cells.indices { result.cells[index] = maps.reduce(0) { $0 + $1.cells[index] } / Float(maps.count) }
        return result
    }

    /// O meio da imagem e, em qualquer outro ponto dela, a posição lateral do corte.
    var center: Vec3 { side.middle }
    func side(at point: Vec3) -> Double { side.middle.x + (point.y - side.middle.y) * side.back + (point.z - side.middle.z) * side.up }

    /// Cada célula comparada com as vizinhas: quantos desvios padrão acima ou abaixo da média delas. O brilho de referência é o do corpo:
    /// o que é mais fraco que `faint` do sinal mais forte é ruído do ar, que em um campo grande passa da metade da imagem.
    private static func leveled(_ values: [Float], inside: [Float], rows: Int, columns: Int, faint: Float) -> [Float] {
        let sorted = zip(values, inside).filter { $0.1 > 0 && $0.0 > 0 }.map(\.0).sorted()
        let noise = sorted.isEmpty ? 0 : faint * sorted[sorted.count * 99 / 100], body = sorted.drop { $0 <= noise }
        guard !body.isEmpty else { return [Float](repeating: 0, count: values.count) }
        let middle = body[body.startIndex + body.count / 2]
        let logs = values.map { log1p($0 / middle) }, weight = blurred(inside, rows, columns)
        let mean = zip(blurred(zip(logs, inside).map { $0 * $1 }, rows, columns), weight).map { $0 / max($1, 1e-3) }
        let deviations = logs.indices.map { (logs[$0] - mean[$0]) * (logs[$0] - mean[$0]) * inside[$0] }
        let variance = zip(blurred(deviations, rows, columns), weight).map { $0 / max($1, 1e-3) }
        return logs.indices.map { min(max((logs[$0] - mean[$0]) / (max(variance[$0], 1e-4).squareRoot() + 0.05), -2.5), 2.5) * inside[$0] }
    }

    private static func blurred(_ values: [Float], _ rows: Int, _ columns: Int) -> [Float] {
        let radius = Int(3 * sigma), spread = 2 * sigma * sigma
        let kernel: [Float] = (-radius...radius).map { (k: Int) -> Float in Float(exp(-Double(k * k) / spread)) }
        let total: Float = kernel.reduce(0, +)
        func pass(_ input: [Float], count: Int, stride: Int, lines: Int, jump: Int) -> [Float] {
            var output = [Float](repeating: 0, count: input.count)
            input.withUnsafeBufferPointer { from in
                for line in 0..<lines {
                    for at in 0..<count {
                        var sum: Float = 0
                        let start = line * jump + at * stride
                        for k in max(-radius, -at)...min(radius, count - 1 - at) { sum += kernel[k + radius] * from[start + k * stride] }
                        output[start] = sum / total
                    }
                }
            }
            return output
        }
        return pass(pass(values, count: columns, stride: 1, lines: rows, jump: columns), count: rows, stride: columns, lines: columns, jump: 1)
    }
}

enum SagittalMatch {
    struct Found: Equatable, Sendable {
        /// Quanto somar à posição de um ponto do exame atual para achar o mesmo ponto no anterior, em mm.
        var shift: Vec3
        /// A semelhança (até 1) e quanto ela passa da melhor posição a mais de `apartMM` dali.
        var score: Double
        var margin: Double
        /// Falso: a vértebra pode ser a vizinha.
        var isCertain: Bool
    }

    /// Menos que a distância entre dois discos.
    private static let apartMM = 15.0
    /// De um exame para o outro, o corpo não sobe nem desce na mesa mais que isto, em mm.
    private static let backMM = 36.0
    /// Sem certeza, vale a melhor posição até esta distância do que dizem os centros das imagens, em mm.
    private static let nearMM = 30.0
    /// Escolhidos em 78 pares de RM públicos do mesmo paciente: os 45 que passam estão no nível certo. De pacientes diferentes, não passou
    /// nenhum em 465. Na TC, com sagitais reformatados de exames públicos, passam 10 de 17, todos certos; de pacientes diferentes, 1 em 272.
    private static let (enough, clear) = (0.4, 0.15)

    /// Quanto uma altura pode passar do campo de um sagital e ainda ser localizada por ele, em mm.
    private static let beyondMM = 20.0

    /// Os tipos de sagital que servem, do melhor para o pior. Na TC a escala de cinza é uma só: sem o mesmo filtro nos dois exames, qualquer um.
    private static func kinds(of modality: String) -> [Set<SequenceKind>] {
        modality.uppercased() == "CT" ? [[.ctBone], [.ctBrain], [.ctContrast], [.ctBone, .ctBrain, .ctContrast, .cta, .other]]
            : [[.t2], [.stir], [.t1], [.t1Contrast]]
    }

    /// Os sagitais que dizem onde `current` está no outro exame: um deste exame, que passe pela altura `height`, e os do mesmo tipo do
    /// outro, primeiro o do mesmo trecho.
    static func sagittals(for current: SeriesInfo, at height: Double?, in own: [SeriesInfo], and other: [SeriesInfo]) -> (own: SeriesInfo, other: [SeriesInfo])? {
        func usable(_ list: [SeriesInfo], _ kinds: Set<SequenceKind>) -> [(series: SeriesInfo, heights: (center: Double, range: ClosedRange<Double>))] {
            list.compactMap { item in
                guard item.modality == current.modality, item.plane == .sagittal, item.imageCount >= 3, kinds.contains(SeriesClassifier.classify(item)),
                      !SeriesClassifier.isCounting(item.description), let heights = item.header?.heights else { return nil }
                return (item, heights)
            }.sorted { ($0.heights.center, $0.series.uid) < ($1.heights.center, $1.series.uid) }
        }
        for kinds in kinds(of: current.modality) {
            let mine = usable(own, kinds), others = usable(other, kinds)
            let here = mine.indices.filter { index in
                let item = mine[index], frame = item.series.header?.frameOfReference, wanted = current.header?.frameOfReference
                guard frame == nil || wanted == nil || frame == wanted else { return false }
                let range = item.heights.range
                return height.map { (range.lowerBound - beyondMM...range.upperBound + beyondMM).contains($0) } ?? true
            }.min { abs(mine[$0].heights.center - (height ?? 0)) < abs(mine[$1].heights.center - (height ?? 0)) }
            guard let here, !others.isEmpty else { continue }
            // Tantas partes quanto neste exame: a mesma, de baixo para cima. Senão, a do mesmo nome.
            let name = SeriesClassifier.normalize(mine[here].series.description)
            let twin = mine.count == others.count ? here : others.firstIndex { SeriesClassifier.normalize($0.series.description) == name } ?? 0
            return (mine[here].series, [others[twin].series] + others.indices.filter { $0 != twin }.prefix(3).map { others[$0].series })
        }
        return nil
    }

    /// A menor distância entre dois cortes que interessam, em mm: nos reformatados a cada milímetro, um de cada três.
    static let stepMM = 2.9

    /// Os cortes que basta ler de uma pilha de `count`: os três do meio e, do outro exame, até cinco para cada lado.
    static func needed(of count: Int, isPrior: Bool) -> Range<Int> {
        let margin = isPrior ? 5 : 1
        return max(0, count / 2 - margin)..<min(count, count / 2 + margin + 1)
    }

    /// `current` e `prior`: os cortes do meio de duas séries sagitais do mesmo tipo, na ordem em que estão lado a lado.
    static func find(_ current: [PlacedSlice], in prior: [PlacedSlice], isCT: Bool) -> Found? {
        let own = current.compactMap { SagittalMap($0, isCT: isCT) }, other = prior.compactMap { SagittalMap($0, isCT: isCT) }
        guard let free = search(own, other, near: nil) else { return nil }
        return free.isCertain ? free : search(own, other, near: nearMM) ?? free
    }

    private static func search(_ own: [SagittalMap], _ other: [SagittalMap], near: Double?) -> Found? {
        guard let mine = SagittalMap.mean(own[...]) else { return nil }
        // Um corte e os dois vizinhos.
        let thick = other.indices.compactMap { SagittalMap.mean(other[max(0, $0 - 1)..<min(other.count, $0 + 2)]) }
        // Primeiro a altura e a profundidade, em três posições laterais.
        let half = other.count / 2, tries = [half - 2, half, half + 2].filter(thick.indices.contains)
        guard let first = tries.compactMap({ best(mine, thick[$0], near: near) }).max(by: { $0.score < $1.score }) else { return nil }
        // Com elas, a posição lateral, corte a corte: a do meio entre as respostas de cada um.
        let level = Vec3(x: 0, y: first.back, z: first.up), sides = own.compactMap { sideShift(of: $0, in: other, at: level) }.sorted()
        guard !sides.isEmpty else { return nil }
        let side = sides[sides.count / 2], point = mine.center + level
        guard let nearest = thick.min(by: { abs($0.side(at: point) - mine.center.x - side) < abs($1.side(at: point) - mine.center.x - side) }),
              let last = best(mine, nearest, near: near) else { return nil }
        return Found(shift: Vec3(x: side, y: last.back, z: last.up), score: last.score, margin: last.margin,
                     isCertain: near == nil && last.score >= enough && last.margin >= clear)
    }

    /// Quanto o corte está deslocado para o lado: onde, entre os cortes do outro exame, está o mais parecido com ele.
    private static func sideShift(of map: SagittalMap, in other: [SagittalMap], at level: Vec3) -> Double? {
        let likeness = other.map { score(map, $0, level) }, point = map.center + level
        guard let top = likeness.indices.max(by: { likeness[$0] < likeness[$1] }), likeness[top] > 0 else { return nil }
        let side = other[top].side(at: point) - map.center.x
        guard top > 0, top + 1 < other.count else { return side }
        let step = (other[top + 1].side(at: point) - other[top - 1].side(at: point)) / 2
        return side + vertex(likeness[top - 1], likeness[top], likeness[top + 1]) * step
    }

    /// Onde está o máximo entre três valores igualmente espaçados, em passos a partir do meio.
    private static func vertex(_ before: Double, _ here: Double, _ after: Double) -> Double {
        let bend = before - 2 * here + after
        return bend < -1e-9 ? min(max(0.5 * (before - after) / bend, -0.5), 0.5) : 0
    }

    /// A semelhança com `b` deslocado de `shift`, com um passo de folga em cada direção.
    private static func score(_ a: SagittalMap, _ b: SagittalMap, _ shift: Vec3) -> Double {
        let cell = SagittalMap.cellMM, overlap = Overlap(a, b)
        let up = Int(((shift.z + a.bottom - b.bottom) / cell).rounded()), back = Int(((shift.y + a.front - b.front) / cell).rounded())
        return (up - 1...up + 1).flatMap { row in (back - 1...back + 1).compactMap { overlap.score(up: row, back: $0) } }.max() ?? -1
    }

    /// A melhor posição de `a` sobre `b`. `near`: só até esta distância do que dizem os centros das duas imagens.
    private static func best(_ a: SagittalMap, _ b: SagittalMap, near: Double?) -> (up: Double, back: Double, score: Double, margin: Double)? {
        let cell = SagittalMap.cellMM, overlap = Overlap(a, b), reach = Int(backMM / cell), level = Int(((a.front - b.front) / cell).rounded())
        let middle = Double(b.rows - a.rows) / 2
        // Por altura, a melhor profundidade.
        var line: [Int: (score: Double, back: Int)] = [:]
        for up in (1 - a.rows)..<b.rows where near.map({ abs(Double(up) - middle) * cell <= $0 }) ?? true {
            for back in (level - reach)...(level + reach) {
                guard let score = overlap.score(up: up, back: back) else { continue }
                if score > line[up]?.score ?? -1 { line[up] = (score, back) }
            }
        }
        guard let top = line.max(by: { ($0.value.score, $1.key) < ($1.value.score, $0.key) }) else { return nil }
        let second = line.filter { Double(abs($0.key - top.key)) * cell > apartMM }.map(\.value.score).max() ?? 0
        var fine = 0.0
        if let below = line[top.key - 1]?.score, let above = line[top.key + 1]?.score { fine = vertex(below, top.value.score, above) }
        return ((Double(top.key) + fine) * cell + b.bottom - a.bottom, Double(top.value.back) * cell + b.front - a.front, top.value.score,
                top.value.score - second)
    }

    /// A semelhança entre dois mapas em cada posição de um sobre o outro.
    private struct Overlap {
        private let a: SagittalMap
        private let b: SagittalMap
        private let squaresA: Sums
        private let squaresB: Sums
        /// Menos que isto em comum, em células, não diz nada.
        private let least: Double

        init(_ a: SagittalMap, _ b: SagittalMap) {
            (self.a, self.b) = (a, b)
            (squaresA, squaresB) = (Sums(a), Sums(b))
            least = 0.4 * Double(min(a.area, b.area))
        }

        /// `a` com a primeira linha na linha `up` de `b` e a primeira coluna na coluna `back`.
        func score(up: Int, back: Int) -> Double? {
            let bottom = max(0, -up), top = min(a.rows, b.rows - up), first = max(0, -back), last = min(a.columns, b.columns - back)
            guard top > bottom, last > first, Double((top - bottom) * (last - first)) >= least else { return nil }
            var sum: Float = 0
            a.cells.withUnsafeBufferPointer { from in
                b.cells.withUnsafeBufferPointer { to in
                    for row in bottom..<top {
                        let (own, other) = (row * a.columns, (row + up) * b.columns + back)
                        for column in first..<last { sum += from[own + column] * to[other + column] }
                    }
                }
            }
            let size = squaresA.sum(bottom..<top, first..<last) * squaresB.sum(bottom + up..<top + up, first + back..<last + back)
            return size > 1e-6 ? Double(sum) / size.squareRoot() : nil
        }
    }

    /// Somas dos quadrados de qualquer retângulo de um mapa.
    private struct Sums {
        private let columns: Int
        private var table: [Double]

        init(_ map: SagittalMap) {
            columns = map.columns + 1
            table = [Double](repeating: 0, count: (map.rows + 1) * columns)
            for row in 0..<map.rows {
                var line = 0.0
                for column in 0..<map.columns {
                    let value = Double(map.cells[row * map.columns + column])
                    line += value * value
                    table[(row + 1) * columns + column + 1] = table[row * columns + column + 1] + line
                }
            }
        }

        func sum(_ rows: Range<Int>, _ across: Range<Int>) -> Double {
            table[rows.upperBound * columns + across.upperBound] - table[rows.lowerBound * columns + across.upperBound]
                - table[rows.upperBound * columns + across.lowerBound] + table[rows.lowerBound * columns + across.lowerBound]
        }
    }
}
