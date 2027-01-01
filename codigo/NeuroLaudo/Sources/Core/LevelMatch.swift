//  NeuroLaudo — acha, no exame anterior, o corte do mesmo nível do atual, pelo conteúdo das imagens.
//
//  A posição da mesa muda de um exame para o outro, então a coordenada do DICOM não serve. Cada corte vira uma
//  miniatura; a melhor sobreposição entre as duas pilhas de miniaturas dá a diferença de posição, em milímetros.

import Foundation

/// Um corte como veio da imagem.
struct SliceImage: Sendable {
    /// Posição ao longo da normal dos cortes, em mm.
    var position: Double
    var width: Int
    var height: Int
    var columnSpacing: Double
    var rowSpacing: Double
    /// Onde a primeira linha está, no sentido das linhas, em mm. Com o gantry inclinado, ela anda de um corte para o outro.
    var top = 0.0
    var pixels: [Float]
}

/// Um corte resumido em uma grade de células de `LevelMatch.cellMM`.
struct SliceSketch: Equatable, Sendable {
    var position: Double
    var columns: Int
    var rows: Int
    var top = 0.0
    var cells: [Float]
}

/// A pilha de miniaturas de uma série, centrada no conteúdo e pronta para comparar.
struct LevelStack: Sendable {
    /// Posições em ordem crescente.
    var positions: [Double]
    /// Uma miniatura por posição, com média zero e norma um; vazia no corte sem conteúdo.
    var thumbs: [[Float]]
    /// As mesmas miniaturas como vieram, com `LevelMatch.reach` células a mais de cada lado, e onde há imagem (1) ou não (0).
    var wide: [[Float]]
    var seen: [[Float]]
    /// Quanto cada corte anda no plano, no sentido das linhas, para cada milímetro de posição: só com o gantry inclinado não é zero.
    var shear = 0.0

    var contentPositions: [Double] { zip(positions, thumbs).filter { !$0.1.isEmpty }.map(\.0) }

    /// Um corte sim, um não.
    var everyOther: LevelStack {
        func half<T>(_ all: [T]) -> [T] { stride(from: 0, to: all.count, by: 2).map { all[$0] } }
        return LevelStack(positions: half(positions), thumbs: half(thumbs), wide: half(wide), seen: half(seen), shear: shear)
    }
}

/// Onde a cabeça do exame atual está no anterior.
struct LevelFit: Equatable, Sendable {
    /// Quanto somar à posição de um corte atual para achar a do mesmo nível, no meio da imagem.
    var offsetMM: Double
    var score: Double
    var isCertain: Bool
    /// Graus entre os cortes dos dois exames, com a cabeça mais ou menos fletida ou o gantry inclinado.
    var tilt = 0.0
    /// Com os cortes inclinados, `offsetMM` vale na posição `middle` e muda `stretch` a cada milímetro.
    var middle = 0.0
    var stretch = 0.0

    func offset(at position: Double) -> Double { offsetMM + (position - middle) * stretch }
}

enum LevelMatch {
    static let cellMM = 6.0
    /// Lado da miniatura, em células (cerca de 19 cm).
    static let side = 32
    /// Abaixo disto a sobreposição não é confiável.
    static let minimumScore = 0.4
    /// Entre a de cima e esta, o nível é só provável. Nos pares reais do mesmo paciente, a menor foi 0,59; em uma cabeça comparada com um
    /// abdome, 0,41.
    static let certainScore = 0.5
    /// Uma série com menos que isto de altura, em mm, é um bloco: poucos cortes, e a cabeça procurada também no plano.
    static let slabMM = 70.0
    /// Até onde a cabeça é procurada no plano, em células (18 mm).
    static let reach = 3
    /// Quanto a melhor posição tem de ganhar das que ficam a mais de 8 mm dela, em um bloco, para não haver dúvida.
    static let certainMargin = 0.04
    /// Fora desta faixa, em UH, a TC é cortada: o osso não pode decidir sozinho.
    static let hounsfield: ClosedRange<Float> = -100...150

    /// Resume um corte: a média de até 3 x 3 pontos por célula.
    static func sketch(_ image: SliceImage, isCT: Bool) -> SliceSketch {
        let columns = max(1, Int((Double(image.width) * image.columnSpacing / cellMM).rounded(.down)))
        let rows = max(1, Int((Double(image.height) * image.rowSpacing / cellMM).rounded(.down)))
        var cells = [Float](repeating: 0, count: columns * rows)
        guard image.pixels.count == image.width * image.height, image.width > 0, image.height > 0 else {
            return SliceSketch(position: image.position, columns: columns, rows: rows, top: image.top, cells: cells)
        }
        let stepX = cellMM / image.columnSpacing, stepY = cellMM / image.rowSpacing
        image.pixels.withUnsafeBufferPointer { pixels in
            for row in 0..<rows {
                for column in 0..<columns {
                    var sum: Float = 0
                    for a in 0..<3 {
                        let y = min(image.height - 1, Int((Double(row) + (Double(a) + 0.5) / 3) * stepY))
                        for b in 0..<3 {
                            let x = min(image.width - 1, Int((Double(column) + (Double(b) + 0.5) / 3) * stepX))
                            let value = pixels[y * image.width + x]
                            sum += isCT ? min(max(value, hounsfield.lowerBound), hounsfield.upperBound) : value
                        }
                    }
                    cells[row * columns + column] = sum / 9
                }
            }
        }
        return SliceSketch(position: image.position, columns: columns, rows: rows, top: image.top, cells: cells)
    }

    /// Centra as miniaturas no conteúdo da série e as normaliza. `nil` se não há conteúdo.
    static func stack(_ sketches: [SliceSketch]) -> LevelStack? {
        let sorted = sketches.sorted { $0.position < $1.position }
        let all = sorted.flatMap(\.cells).filter(\.isFinite).sorted()
        guard all.count >= 100 else { return nil }
        let low = all[all.count / 100], high = all[all.count - 1 - all.count / 100]
        guard high > low else { return nil }
        let threshold = low + 0.25 * (high - low)
        var sumX = 0.0, sumY = 0.0, count = 0.0
        for sketch in sorted {
            for row in 0..<sketch.rows {
                for column in 0..<sketch.columns where sketch.cells[row * sketch.columns + column] > threshold {
                    sumX += Double(column); sumY += Double(row); count += 1
                }
            }
        }
        guard count > 0 else { return nil }
        let left = Int((sumX / count).rounded()) - side / 2, top = Int((sumY / count).rounded()) - side / 2
        let minimumCells = max(8, side * side / 60)
        var stack = LevelStack(positions: sorted.map(\.position), thumbs: [], wide: [], seen: [], shear: shear(sorted))
        for sketch in sorted {
            var thumb = [Float](repeating: low, count: side * side)
            var wide = [Float](repeating: low, count: edge * edge), seen = [Float](repeating: 0, count: edge * edge)
            var filled = 0
            for row in 0..<edge {
                for column in 0..<edge {
                    let x = left - reach + column, y = top - reach + row
                    guard x >= 0, y >= 0, x < sketch.columns, y < sketch.rows else { continue }
                    let value = min(max(sketch.cells[y * sketch.columns + x], low), high)
                    wide[row * edge + column] = value
                    seen[row * edge + column] = 1
                    let inner = (row: row - reach, column: column - reach)
                    guard inner.row >= 0, inner.column >= 0, inner.row < side, inner.column < side else { continue }
                    thumb[inner.row * side + inner.column] = value
                    if value > threshold { filled += 1 }
                }
            }
            stack.thumbs.append(filled < minimumCells ? [] : normalized(thumb))
            stack.wide.append(wide)
            stack.seen.append(seen)
        }
        return stack
    }

    /// A reta que melhor diz onde cada corte começa, pela posição dele.
    private static func shear(_ sketches: [SliceSketch]) -> Double {
        let count = Double(sketches.count)
        let position = sketches.reduce(0) { $0 + $1.position } / count, top = sketches.reduce(0) { $0 + $1.top } / count
        var both = 0.0, own = 0.0
        for sketch in sketches {
            both += (sketch.position - position) * (sketch.top - top)
            own += (sketch.position - position) * (sketch.position - position)
        }
        return own > 0 ? both / own : 0
    }

    /// Lado de `LevelStack.wide`, em células.
    private static let edge = side + 2 * reach

    private static func normalized(_ values: [Float]) -> [Float] {
        let mean = values.reduce(0, +) / Float(max(values.count, 1))
        var out = values.map { $0 - mean }
        let norm = out.reduce(0) { $0 + $1 * $1 }.squareRoot()
        guard norm > 1e-6 else { return [] }
        for i in out.indices { out[i] /= norm }
        return out
    }

    /// Quanto somar à posição de um corte atual para achar a do mesmo nível no exame anterior. `nil`: não deu para saber.
    /// `near`: só entre estes valores, quando já se sabe mais ou menos onde ele está. `isSameTarget`: quem fez os exames centrou os dois
    /// blocos no mesmo alvo (os ouvidos, a sela); na dúvida, vale a diferença entre os meios deles.
    static func offset(from current: LevelStack, to prior: LevelStack, near: ClosedRange<Double>? = nil,
                       isSameTarget: Bool = false) -> LevelFit? {
        guard let c0 = current.contentPositions.first, let c1 = current.contentPositions.last,
              let p0 = prior.contentPositions.first, let p1 = prior.contentPositions.last else { return nil }
        let low = max(p0 - c1, near?.lowerBound ?? -.infinity), high = min(p1 - c0, near?.upperBound ?? .infinity)
        if min(c1 - c0, p1 - p0) < slabMM {
            let areBoth = max(c1 - c0, p1 - p0) < slabMM
            return slabOffset(from: current, to: prior, low: low, high: high, middle: isSameTarget && areBoth ? (p0 + p1 - c0 - c1) / 2 : nil)
        }
        var best = (offset: 0.0, score: -1.0)
        func tryOffsets(_ from: Double, _ to: Double, step: Double) {
            var offset = from
            while offset <= to + 1e-9 {
                let value = score(current, prior, offset: offset)
                if value > best.score { best = (offset, value) }
                offset += step
            }
        }
        tryOffsets(low, high, step: 3)
        return tilted(from: current, to: prior, around: best.offset, within: low...max(low, high))
    }

    // MARK: cabeça em outra inclinação

    /// A cabeça mais ou menos fletida, ou o gantry inclinado, em um dos exames: em torno de `start`, as duas pilhas são comparadas também
    /// inclinadas uma em relação à outra. Medido em tomografias reais (docs/ANALISE-PLANTAO.md).
    private static func tilted(from current: LevelStack, to prior: LevelStack, around start: Double,
                               within limits: ClosedRange<Double>) -> LevelFit? {
        var best = Trial()
        func attempt(_ own: LevelStack, _ offset: Double, _ tilt: Double, _ shifts: [Shift], step: Int = 1) {
            guard limits.contains(offset) else { return }
            let overlap = Overlap(own, prior, offset: offset, tilt: tilt, step: step)
            for shift in shifts {
                let value = overlap.score(shift)
                if value > best.score { best = Trial(offset: offset, tilt: tilt, shift: shift, score: value) }
            }
        }
        // Para achar a inclinação, bastam metade dos cortes e um quarto das células; quem decide entre as três melhores são todos.
        let sparse = current.contentPositions.count >= 24 ? current.everyOther : current
        let shifts = [-2, 0, 2].map { Shift(x: 0, y: $0) }
        var found: [Trial] = []
        for tilt in stride(from: -30.0, through: 30, by: 10) {
            best = Trial()
            for move in -9...9 { attempt(sparse, start + Double(move) * 4, tilt, shifts, step: 2) }
            found.append(best)
        }
        best = Trial()
        for trial in found.sorted(by: { $0.score > $1.score }).prefix(3) where trial.score > 0 {
            attempt(current, trial.offset, trial.tilt, [trial.shift])
        }
        for (millimeters, degrees) in [(2.0, 5.0), (1.0, 2.5), (0.5, 1.25)] {
            var last: Double
            repeat {
                last = best.score
                let center = best
                attempt(current, center.offset, center.tilt, center.shift.neighbors)
                for move in [-millimeters, millimeters] { attempt(current, center.offset + move, center.tilt, [center.shift]) }
                for turn in [-degrees, degrees] { attempt(current, center.offset, center.tilt + turn, [center.shift]) }
            } while best.score > last + 1e-4
        }
        guard best.score >= minimumScore else { return nil }
        let cosine = cos(best.tilt * .pi / 180), sine = sin(best.tilt * .pi / 180)
        // Deslocar a imagem inclinada também muda a altura.
        return LevelFit(offsetMM: best.offset + Double(best.shift.y) * cellMM * sine, score: best.score,
                        isCertain: best.score >= certainScore, tilt: best.tilt, middle: Overlap.middle(of: current), stretch: current.shear * sine + cosine - 1)
    }

    // MARK: blocos finos

    /// Com poucos cortes, a cabeça fora do lugar no campo pesa mais que a anatomia: cada posição é tentada também com a cabeça
    /// deslocada no plano, e só conta o que os dois campos mostram. Medido em pares reais (docs/ANALISE-PLANTAO.md).
    private static func slabOffset(from current: LevelStack, to prior: LevelStack, low: Double, high: Double,
                                   middle: Double?) -> LevelFit? {
        func doubt(_ offset: Double) -> Double { middle.map { 0.04 * min(pow((offset - $0) / 12, 2), 1.5) } ?? 0 }
        var tried: [(offset: Double, shift: Shift, score: Double)] = []
        var offset = low
        while offset <= high + 1e-9 {
            let overlap = Overlap(current, prior, offset: offset)
            var best = (shift: Shift(x: 0, y: 0), score: -1.0)
            func tryShift(_ shift: Shift) {
                let value = overlap.score(shift)
                if value > best.score { best = (shift, value) }
            }
            for y in [-2, 0, 2] { for x in [-2, 0, 2] { tryShift(Shift(x: x, y: y)) } }
            var center: Shift
            repeat {
                center = best.shift
                center.neighbors.forEach(tryShift)
            } while best.shift != center
            tried.append((offset, best.shift, best.score))
            offset += 3
        }
        guard let first = tried.max(by: { $0.score - doubt($0.offset) < $1.score - doubt($1.offset) }) else { return nil }
        var best = (offset: first.offset, score: first.score)
        for step in -6...6 where step != 0 {
            let near = first.offset + Double(step) / 2
            let value = Overlap(current, prior, offset: near).score(first.shift)
            if value - doubt(near) > best.score - doubt(best.offset) { best = (near, value) }
        }
        guard best.score >= minimumScore else { return nil }
        let rival = tried.filter { abs($0.offset - best.offset) > 8 }.map { $0.score - doubt($0.offset) }.max() ?? -1
        let isCentered = middle.map { abs(best.offset - $0) <= 8 } ?? true
        return LevelFit(offsetMM: best.offset, score: best.score,
                        isCertain: isCentered && best.score - doubt(best.offset) - rival >= certainMargin)
    }

    /// Uma posição, uma inclinação e um deslocamento no plano já experimentados.
    private struct Trial {
        var offset = 0.0
        var tilt = 0.0
        var shift = Shift(x: 0, y: 0)
        var score = -1.0
    }

    /// Deslocamento da cabeça no plano, em células.
    private struct Shift: Equatable {
        var x: Int
        var y: Int

        /// Os oito em volta, até onde a cabeça é procurada.
        var neighbors: [Shift] {
            var all: [Shift] = []
            for row in max(-reach, y - 1)...min(reach, y + 1) {
                for column in max(-reach, x - 1)...min(reach, x + 1) where row != y || column != x { all.append(Shift(x: column, y: row)) }
            }
            return all
        }
    }

    /// Os cortes do exame atual com o que o anterior mostra no mesmo lugar, para uma diferença de posição e de inclinação (`tilt`, em graus).
    private struct Overlap {
        private var pairs: [(own: [Float], ownSeen: [Float], other: [Float], otherSeen: [Float])] = []
        private var count = 0.0
        /// Com menos células que isto em comum, a semelhança não quer dizer nada.
        private var enough: Float = 0
        /// De quantas em quantas linhas e colunas se compara; com 2, os deslocamentos no plano têm de ser pares.
        private let step: Int

        /// Em torno de onde os cortes giram: o meio do que o exame atual mostra.
        static func middle(of stack: LevelStack) -> Double {
            let content = stack.contentPositions
            return ((content.first ?? 0) + (content.last ?? 0)) / 2
        }

        /// Sem `tilt`, corte a corte, cada um centrado como veio.
        init(_ current: LevelStack, _ prior: LevelStack, offset: Double, tilt: Double? = nil, step: Int = 1) {
            self.step = step
            let gap = max(medianGap(prior.positions) * 1.6, 0.1), middle = Overlap.middle(of: current), center = Double(edge - 1) / 2
            let turn = (tilt ?? 0) * .pi / 180, cosine = cos(turn), sine = sin(turn)
            let ownShear = tilt == nil ? 0 : current.shear, otherShear = tilt == nil ? 0 : prior.shear
            var compared = 0, j = 0
            for k in current.positions.indices {
                let height = current.positions[k] - middle
                var other = [Float](repeating: 0, count: edge * edge), seen = other
                var rows = 0, isEmpty = current.thumbs[k].isEmpty
                for row in stride(from: 0, to: edge, by: step) {
                    let depth = (Double(row) - center) * cellMM + ownShear * height
                    let rise = depth * sine + height * (cosine - 1), wanted = current.positions[k] + offset + rise
                    let across = depth * cosine - height * sine - otherShear * (height + rise)
                    let source = Int((across / cellMM + center).rounded())
                    guard source >= 0, source < edge else { continue }
                    while j > 0, prior.positions[j] > wanted { j -= 1 }
                    while j + 1 < prior.positions.count, prior.positions[j + 1] <= wanted { j += 1 }
                    guard prior.positions[j] <= wanted + 1e-6 else { continue }
                    let next = min(j + 1, prior.positions.count - 1), distance = prior.positions[next] - prior.positions[j]
                    guard wanted <= prior.positions[next] + (next == j ? 0.5 : 0), distance <= gap else { continue }
                    if row >= reach, row < reach + side { rows += step }
                    if !prior.thumbs[j].isEmpty || !prior.thumbs[next].isEmpty { isEmpty = false }
                    let weight = distance > 1e-6 ? Float((wanted - prior.positions[j]) / distance) : 0
                    let to = row * edge, from = source * edge
                    let below = prior.wide[j], above = prior.wide[next], seenBelow = prior.seen[j], seenAbove = prior.seen[next]
                    for i in stride(from: 0, to: edge, by: step) {
                        other[to + i] = below[from + i] * (1 - weight) + above[from + i] * weight
                        seen[to + i] = seenBelow[from + i] * seenAbove[from + i]
                    }
                }
                guard rows > side / 2, !isEmpty else { continue }
                compared += 1
                pairs.append((current.wide[k], current.seen[k], other, seen))
            }
            // Uma sobreposição pequena não pode ganhar por acaso.
            let own = current.thumbs.filter { !$0.isEmpty }.count
            let others = Double(prior.contentPositions.count) * medianGap(prior.positions) / max(medianGap(current.positions), 0.1)
            count = max(Double(compared), 0.5 * min(Double(own), others), 1)
            func inside(_ seen: [Float]) -> Float { seen.reduce(0, +) * Float(side * side) / Float(edge * edge) }
            let fields = min(pairs.map { inside($0.ownSeen) }.max() ?? 0, pairs.map { inside($0.otherSeen) }.max() ?? 0)
            enough = min(0.25 * Float(side * side), 0.6 * fields)
        }

        func score(_ shift: Shift) -> Double {
            var sum = 0.0
            for pair in pairs { sum += Double(likeness(pair, shift)) }
            return sum / count
        }

        private func likeness(_ pair: (own: [Float], ownSeen: [Float], other: [Float], otherSeen: [Float]), _ shift: Shift) -> Float {
            var n: Float = 0, a: Float = 0, b: Float = 0, aa: Float = 0, bb: Float = 0, ab: Float = 0
            pair.own.withUnsafeBufferPointer { own in pair.ownSeen.withUnsafeBufferPointer { ownSeen in
            pair.other.withUnsafeBufferPointer { other in pair.otherSeen.withUnsafeBufferPointer { otherSeen in
                let first = reach + reach % step
                for row in stride(from: first, to: reach + side, by: step) {
                    var i = row * edge + first, j = (row + shift.y) * edge + first + shift.x
                    for _ in stride(from: first, to: reach + side, by: step) {
                        let m = ownSeen[i] * otherSeen[j], x = own[i] * m, y = other[j] * m
                        n += m; a += x; b += y
                        aa += x * x; bb += y * y; ab += x * y
                        i += step; j += step
                    }
                }
            } } } }
            guard n * Float(step * step) > enough, n > 0 else { return 0 }
            let varianceA = aa - a * a / n, varianceB = bb - b * b / n
            guard varianceA > 1e-6 * aa, varianceB > 1e-6 * bb else { return 0 }
            return (ab - a * b / n) / (varianceA * varianceB).squareRoot()
        }
    }

    private static func score(_ current: LevelStack, _ prior: LevelStack, offset: Double) -> Double {
        let gap = medianGap(prior.positions) * 1.6
        var sum = 0.0, compared = 0
        var j = 0
        for (position, thumb) in zip(current.positions, current.thumbs) {
            let wanted = position + offset
            while j + 1 < prior.positions.count, prior.positions[j + 1] <= wanted { j += 1 }
            guard prior.positions[j] <= wanted + 1e-6 else { continue }
            let next = min(j + 1, prior.positions.count - 1)
            let distance = prior.positions[next] - prior.positions[j]
            // Fora da pilha anterior, ou em um buraco dela, não há com que comparar.
            guard wanted <= prior.positions[next] + (next == j ? 0.5 : 0), distance <= max(gap, 0.1) else { continue }
            let weight = distance > 1e-6 ? Float((wanted - prior.positions[j]) / distance) : 0
            let a = prior.thumbs[j], b = prior.thumbs[next]
            if thumb.isEmpty, a.isEmpty, b.isEmpty { continue }
            compared += 1
            guard !thumb.isEmpty, !(a.isEmpty && b.isEmpty) else { continue }
            var dot: Float = 0, norm: Float = 0
            for k in thumb.indices {
                let value = (a.isEmpty ? 0 : a[k] * (1 - weight)) + (b.isEmpty ? 0 : b[k] * weight)
                dot += thumb[k] * value
                norm += value * value
            }
            if norm > 1e-9 { sum += Double(dot / norm.squareRoot()) }
        }
        // Uma sobreposição pequena não pode ganhar por acaso.
        let contentCurrent = current.thumbs.filter { !$0.isEmpty }.count
        let contentPrior = Double(prior.contentPositions.count) * medianGap(prior.positions) / max(medianGap(current.positions), 0.1)
        let minimum = 0.5 * min(Double(contentCurrent), contentPrior)
        return sum / max(Double(compared), minimum, 1)
    }

    private static func medianGap(_ positions: [Double]) -> Double {
        guard positions.count > 1 else { return 1 }
        let gaps = zip(positions.dropFirst(), positions).map { $0 - $1 }.sorted()
        return max(gaps[gaps.count / 2], 0.1)
    }

    /// Sem alinhamento pelo conteúdo: a posição na mesma fração da pilha com imagem.
    static func proportional(_ position: Double, from current: LevelStack, to prior: LevelStack) -> Double? {
        guard let c0 = current.contentPositions.first, let c1 = current.contentPositions.last, c1 > c0,
              let p0 = prior.contentPositions.first, let p1 = prior.contentPositions.last else { return nil }
        return p0 + min(max((position - c0) / (c1 - c0), 0), 1) * (p1 - p0)
    }
}
