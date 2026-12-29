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
    var pixels: [Float]
}

/// Um corte resumido em uma grade de células de `LevelMatch.cellMM`.
struct SliceSketch: Equatable, Sendable {
    var position: Double
    var columns: Int
    var rows: Int
    var cells: [Float]
}

/// A pilha de miniaturas de uma série, centrada no conteúdo e pronta para comparar.
struct LevelStack: Sendable {
    /// Posições em ordem crescente.
    var positions: [Double]
    /// Uma miniatura por posição, com média zero e norma um; vazia no corte sem conteúdo.
    var thumbs: [[Float]]

    var contentPositions: [Double] { zip(positions, thumbs).filter { !$0.1.isEmpty }.map(\.0) }
}

enum LevelMatch {
    static let cellMM = 6.0
    /// Lado da miniatura, em células (cerca de 19 cm).
    static let side = 32
    /// Abaixo disto a sobreposição não é confiável.
    static let minimumScore = 0.4
    /// Fora desta faixa, em UH, a TC é cortada: o osso não pode decidir sozinho.
    static let hounsfield: ClosedRange<Float> = -100...150

    /// Resume um corte: a média de até 3 x 3 pontos por célula.
    static func sketch(_ image: SliceImage, isCT: Bool) -> SliceSketch {
        let columns = max(1, Int((Double(image.width) * image.columnSpacing / cellMM).rounded(.down)))
        let rows = max(1, Int((Double(image.height) * image.rowSpacing / cellMM).rounded(.down)))
        var cells = [Float](repeating: 0, count: columns * rows)
        guard image.pixels.count == image.width * image.height, image.width > 0, image.height > 0 else {
            return SliceSketch(position: image.position, columns: columns, rows: rows, cells: cells)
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
        return SliceSketch(position: image.position, columns: columns, rows: rows, cells: cells)
    }

    /// Centra as miniaturas no conteúdo da série e as normaliza. `nil` se não há conteúdo.
    static func stack(_ sketches: [SliceSketch]) -> LevelStack? {
        let sorted = sketches.sorted { $0.position < $1.position }
        let all = sorted.flatMap(\.cells).filter(\.isFinite).sorted()
        guard all.count >= 100, let first = all.first else { return nil }
        let low = all[all.count / 100], high = all[all.count - 1 - all.count / 100]
        guard high > low else { return nil }
        _ = first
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
        let thumbs: [[Float]] = sorted.map { sketch in
            var thumb = [Float](repeating: low, count: side * side)
            var filled = 0
            for row in 0..<side {
                for column in 0..<side {
                    let x = left + column, y = top + row
                    guard x >= 0, y >= 0, x < sketch.columns, y < sketch.rows else { continue }
                    let value = min(max(sketch.cells[y * sketch.columns + x], low), high)
                    thumb[row * side + column] = value
                    if value > threshold { filled += 1 }
                }
            }
            return filled < minimumCells ? [] : normalized(thumb)
        }
        return LevelStack(positions: sorted.map(\.position), thumbs: thumbs)
    }

    private static func normalized(_ values: [Float]) -> [Float] {
        let mean = values.reduce(0, +) / Float(max(values.count, 1))
        var out = values.map { $0 - mean }
        let norm = out.reduce(0) { $0 + $1 * $1 }.squareRoot()
        guard norm > 1e-6 else { return [] }
        for i in out.indices { out[i] /= norm }
        return out
    }

    /// Quanto somar à posição de um corte atual para achar a do mesmo nível no exame anterior. `nil`: não deu para saber.
    static func offset(from current: LevelStack, to prior: LevelStack) -> (offsetMM: Double, score: Double)? {
        guard let c0 = current.contentPositions.first, let c1 = current.contentPositions.last,
              let p0 = prior.contentPositions.first, let p1 = prior.contentPositions.last else { return nil }
        let low = p0 - c1, high = p1 - c0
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
        let center = best.offset
        tryOffsets(center - 3, center + 3, step: 0.5)
        return best.score >= minimumScore ? (best.offset, best.score) : nil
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
