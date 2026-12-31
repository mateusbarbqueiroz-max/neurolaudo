import Foundation

/// O eixo de simetria da cabeça em um corte axial ou coronal: a reta em que a imagem mais se parece com o seu espelho. Diz onde fica o
/// lado contralateral também com a cabeça torta. Ao contrário das bordas da cabeça, não se engana com o apoio da tomografia nem com o
/// ruído do fundo de um mapa de ADC (medido em cortes reais: `docs/ANALISE-PLANTAO.md`).
struct HeadAxis: Equatable, Sendable {
    /// Um ponto da reta, em mm a partir do primeiro pixel (colunas e linhas).
    var x: Double
    var y: Double
    /// Quanto a cabeça está torta, em graus.
    var angle: Double

    typealias Place = (x: Double, y: Double)

    /// De um lado ao outro da cabeça.
    private var across: Place { (cos(angle * .pi / 180), sin(angle * .pi / 180)) }

    /// A que distância da reta está um ponto, com sinal: cada lado tem o seu.
    private func side(_ place: Place) -> Double { (place.x - x) * across.x + (place.y - y) * across.y }

    /// O mesmo lugar do outro lado.
    func mirrored(_ place: Place) -> Place {
        let twice = 2 * side(place)
        return (place.x - twice * across.x, place.y - twice * across.y)
    }

    /// Quanto falta, em mm, para dois pontos serem o mesmo lugar dos dois lados; `nil` se são lugares diferentes.
    func gap(_ one: Place, _ other: Place) -> Double? {
        let width = abs(side(other) - side(one)), offset = abs(side(one) + side(other)) / 2
        let along = abs((other.y - one.y) * across.x - (other.x - one.x) * across.y)
        return AreaResult.isMirrored(width: width, offset: offset, along: along) ? offset + along : nil
    }

    // MARK: achar a reta

    /// Abaixo disto a imagem não tem um eixo claro: não é uma cabeça, ou é só ruído.
    static let minimumLikeness = 0.6
    /// O tamanho do pixel da imagem reduzida, em mm.
    private static let stepMM = 2.5
    private static let maximumAngle = 15.0, maximumShiftMM = 50.0

    static func find(_ samples: [Float], width: Int, columnMM: Double, rowMM: Double, isCT: Bool) -> HeadAxis? {
        guard width > 0, columnMM > 0, rowMM > 0,
              let small = Reduced(samples, width: width, columnMM: columnMM, rowMM: rowMM, isCT: isCT) else { return nil }
        // Primeiro de longe, com uma amostra dos pixels; depois, perto das melhores, com todos.
        var coarse: [(angle: Double, shift: Double, likeness: Double)] = []
        for angle in stride(from: -maximumAngle, through: maximumAngle, by: 5) {
            for shift in stride(from: -maximumShiftMM, through: maximumShiftMM, by: 5) {
                if let likeness = small.likeness(angle: angle, shiftMM: shift, every: 2) { coarse.append((angle, shift, likeness)) }
            }
        }
        var best: (angle: Double, shift: Double, likeness: Double)?
        for start in coarse.sorted(by: { $0.likeness > $1.likeness }).prefix(4) {
            guard let likeness = small.likeness(angle: start.angle, shiftMM: start.shift, every: 1) else { continue }
            var here = (angle: start.angle, shift: start.shift, likeness: likeness)
            for step in [2.5, 1.25, 0.6] {
                let around = here
                for turn in [-step, 0, step] {
                    for move in [-step, 0, step] where turn != 0 || move != 0 {
                        guard let other = small.likeness(angle: around.angle + turn, shiftMM: around.shift + move, every: 1), other > here.likeness else { continue }
                        here = (around.angle + turn, around.shift + move, other)
                    }
                }
            }
            if here.likeness > best?.likeness ?? 0 { best = here }
        }
        guard let best, best.likeness >= minimumLikeness else { return nil }
        let turn = best.angle * .pi / 180, center = small.centerMM
        return HeadAxis(x: center.x + best.shift * cos(turn), y: center.y + best.shift * sin(turn), angle: best.angle)
    }

    /// A imagem em pixels de cerca de 2,5 mm, sem os valores extremos.
    private struct Reduced {
        private var values: [Float]
        private let columns: Int, rows: Int
        private let columnMM: Double, rowMM: Double
        /// O centro da imagem reduzida, em mm a partir do primeiro pixel da original.
        let centerMM: Place

        init?(_ samples: [Float], width: Int, columnMM: Double, rowMM: Double, isCT: Bool) {
            let height = samples.count / width
            let blockX = max(1, Int((HeadAxis.stepMM / columnMM).rounded())), blockY = max(1, Int((HeadAxis.stepMM / rowMM).rounded()))
            let (columns, rows) = (width / blockX, height / blockY)
            guard columns >= 24, rows >= 24 else { return nil }
            var values = [Float](repeating: 0, count: columns * rows)
            for row in 0..<rows {
                for column in 0..<columns {
                    var sum: Float = 0
                    for y in (row * blockY)..<((row + 1) * blockY) {
                        for x in (column * blockX)..<((column + 1) * blockX) {
                            let value = samples[y * width + x]
                            // Na TC, um hematoma, o contraste e o osso contam como encéfalo.
                            sum += isCT ? min(max(value, 0), 35) : max(value, 0)
                        }
                    }
                    values[row * columns + column] = sum / Float(blockX * blockY)
                }
            }
            if !isCT {
                // Nada brilha mais que o tecido comum: uma lesão grande de um lado só puxaria a reta para ela.
                let sorted = values.sorted(), floor = 0.15 * sorted[sorted.count * 97 / 100]
                let tissue = sorted[(sorted.firstIndex { $0 > floor } ?? 0)...]
                let level = tissue[tissue.startIndex + tissue.count / 2]
                for index in values.indices { values[index] = min(values[index], level) }
            }
            self.values = Reduced.smooth(values, columns: columns, rows: rows)
            (self.columns, self.rows) = (columns, rows)
            (self.columnMM, self.rowMM) = (columnMM * Double(blockX), rowMM * Double(blockY))
            centerMM = ((Double(columns * blockX) - 1) / 2 * columnMM, (Double(rows * blockY) - 1) / 2 * rowMM)
        }

        private static func smooth(_ values: [Float], columns: Int, rows: Int) -> [Float] {
            var out = values
            for row in 1..<(rows - 1) {
                for column in 1..<(columns - 1) {
                    var sum: Float = 0
                    for y in (row - 1)...(row + 1) { for x in (column - 1)...(column + 1) { sum += values[y * columns + x] } }
                    out[row * columns + column] = sum / 9
                }
            }
            return out
        }

        /// Quanto a imagem se parece com o seu espelho nesta reta: 1 é igual. `nil` se sobra pouca imagem dos dois lados.
        func likeness(angle: Double, shiftMM: Double, every step: Int) -> Double? {
            let turn = angle * .pi / 180, across = (x: cos(turn), y: sin(turn))
            let middle = (x: Double(columns - 1) / 2, y: Double(rows - 1) / 2)
            var count = 0.0, sum = 0.0, squares = 0.0, products = 0.0
            for row in stride(from: 0, to: rows, by: step) {
                for column in stride(from: 0, to: columns, by: step) {
                    let x = (Double(column) - middle.x) * columnMM, y = (Double(row) - middle.y) * rowMM
                    let side = x * across.x + y * across.y - shiftMM
                    guard side > 0 else { continue }
                    let mirroredX = (x - 2 * side * across.x) / columnMM + middle.x, mirroredY = (y - 2 * side * across.y) / rowMM + middle.y
                    guard let other = value(mirroredX, mirroredY) else { continue }
                    let own = Double(values[row * columns + column])
                    count += 1
                    sum += own + other
                    squares += own * own + other * other
                    products += own * other
                }
            }
            guard count * Double(step * step) >= 0.25 * Double(columns * rows) else { return nil }
            let mean = sum / (2 * count), variance = squares / (2 * count) - mean * mean
            return variance > 1e-6 ? (products / count - mean * mean) / variance : nil
        }

        private func value(_ x: Double, _ y: Double) -> Double? {
            guard x >= 0, y >= 0, x <= Double(columns - 1), y <= Double(rows - 1) else { return nil }
            let left = min(Int(x), columns - 2), top = min(Int(y), rows - 2), dx = Float(x - Double(left)), dy = Float(y - Double(top))
            let index = top * columns + left
            let above = values[index] * (1 - dx) + values[index + 1] * dx, below = values[index + columns] * (1 - dx) + values[index + columns + 1] * dx
            return Double(above * (1 - dy) + below * dy)
        }
    }
}
