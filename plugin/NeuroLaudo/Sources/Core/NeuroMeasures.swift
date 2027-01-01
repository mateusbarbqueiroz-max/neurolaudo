//  NeuroLaudo — medidas de neurorradiologia a partir de comprimentos e pontos.
//  Cálculo puro; a leitura das ROIs do visualizador fica em Glue/.

import Foundation

/// Erros com uma frase que o usuário consegue seguir.
enum MeasureError: Error, Equatable {
    case needsTwoLines(found: Int)
    case needsThreeLines(found: Int, windows: [String])
    case needsFourLines(found: Int)
    case needsLineAndPoint
    case degenerate
    case invalidValue(String)
}

extension MeasureError: LocalizedError {
    var errorDescription: String? {
        switch self {
        case .needsTwoLines(let found):
            return "Preciso de duas medidas de comprimento neste corte (encontrei \(found)). "
                + "Desenhe as duas linhas; se houver mais de duas, selecione as duas que valem."
        case .needsThreeLines(let found, let windows):
            return "Preciso de três medidas de comprimento (encontrei \(found)): dois eixos do hematoma em um corte e o "
                + "terceiro em outro plano (coronal ou sagital), no mesmo exame. "
                + (found > 3 ? "Selecione só as três que valem, ou apague as outras. " : "")
                + "Linhas em cada janela aberta deste exame: \(windows.joined(separator: "; "))."
        case .needsFourLines(let found):
            return "Preciso de quatro medidas de comprimento no corte sagital médio (encontrei \(found)): o maior "
                + "diâmetro anteroposterior do corpo caloso e as espessuras do joelho, do corpo e do esplênio. "
                + "Se houver mais de quatro, selecione as quatro que valem. Para o ângulo caloso: ferramenta Ângulo (tecla A), no coronal."
        case .needsLineAndPoint:
            return "Preciso de uma linha sobre a linha média ideal e de um ponto (ou de uma segunda linha) "
                + "no septo pelúcido, neste corte."
        case .degenerate:
            return "Uma das medidas tem comprimento zero. Refaça a linha."
        case .invalidValue(let what):
            return "Valor inválido: \(what)."
        }
    }
}

/// Índice de Evans: maior largura dos cornos frontais dividida pelo maior
/// diâmetro interno do crânio, no mesmo corte axial. Acima de 0,30 sugere
/// ventriculomegalia.
struct EvansResult: Equatable, Sendable {
    static let threshold = 0.30

    var hornsMM: Double
    var skullMM: Double

    var index: Double { hornsMM / skullMM }
    /// Decide pelo número mostrado: 0,303 aparece como 0,30.
    var isEnlarged: Bool { (index * 100).rounded() > Self.threshold * 100 + 0.001 }

    var summary: String {
        let verdict = isEnlarged ? "acima de 0,30 (sugere ventriculomegalia)" : "dentro do limite de 0,30"
        return "Índice de Evans: \(Fmt.number(index, decimals: 2)), \(verdict). "
            + "Cornos frontais \(Fmt.mm(hornsMM)); diâmetro interno do crânio \(Fmt.mm(skullMM))."
    }
}

/// Índice do corpo caloso (Figueira et al., 2007): soma das espessuras do joelho, do corpo e do
/// esplênio dividida pelo maior diâmetro anteroposterior do corpo caloso, no corte sagital médio.
struct CallosalIndexResult: Equatable, Sendable {
    var lengthMM: Double
    var thicknessesMM: [Double]

    var index: Double { thicknessesMM.reduce(0, +) / lengthMM }

    var summary: String {
        "Índice do corpo caloso: \(Fmt.number(index, decimals: 2)). Soma das espessuras do joelho, do corpo e do esplênio "
            + "\(Fmt.mm(thicknessesMM.reduce(0, +))); diâmetro anteroposterior \(Fmt.mm(lengthMM))."
    }
}

/// Ângulo caloso: no coronal perpendicular à linha que une as comissuras anterior e posterior (CA-CP), na altura da comissura
/// posterior, com o vértice no corpo caloso e um lado sobre o teto de cada ventrículo lateral.
struct CallosalAngleResult: Equatable, Sendable {
    /// Ishii et al., Eur Radiol 2008: abaixo deste valor separou a hidrocefalia de pressão normal idiopática da doença de Alzheimer.
    static let threshold = 90
    /// Uma inclinação maior que esta, em relação à mesa, é mais comum no coronal perpendicular ao hipocampo.
    static let maximumTilt = 20.0

    var angleDegrees: Double
    /// Quanto o coronal está inclinado em relação ao da mesa, em graus.
    var tiltDegrees = 0.0

    var value: String { Fmt.degrees(angleDegrees) }
    /// Decide pelo número mostrado.
    var isNarrow: Bool { Int(angleDegrees.rounded()) < Self.threshold }

    var summary: String {
        isNarrow ? "Ângulo caloso: \(value), abaixo de 90°, o que favorece hidrocefalia de pressão normal."
            : "Ângulo caloso: \(value), não reduzido (limite de 90°)."
    }

    var warning: String? {
        guard tiltDegrees > Self.maximumTilt else { return nil }
        return "Este coronal está inclinado \(Fmt.degrees(tiltDegrees)): confira se é perpendicular à linha CA-CP, e não ao hipocampo."
    }
}

/// Volume de hematoma pela fórmula do elipsoide: A × B × C × 0,52 (0,52 é π/6 arredondado).
struct HematomaResult: Equatable, Sendable {
    static let factor = 0.52

    var aMM: Double
    var bMM: Double
    var cMM: Double
    /// O menor ângulo agudo entre duas das três medidas, em graus; a fórmula pede eixos perpendiculares.
    var smallestAngleDegrees: Double?

    /// As três medidas em milímetros; volume em mL (cm³).
    var volumeML: Double { (aMM / 10) * (bMM / 10) * (cMM / 10) * Self.factor }
    var isRoughlyPerpendicular: Bool { (smallestAngleDegrees ?? 90) >= 70 }

    /// "4,0 x 3,0 x 2,0 cm, com volume estimado de 12,5 mL (A x B x C x 0,52)", comum às frases das clínicas.
    var measures: String {
        "\(Fmt.number(aMM / 10, decimals: 1)) x \(Fmt.number(bMM / 10, decimals: 1)) x \(Fmt.number(cMM / 10, decimals: 1)) cm, "
            + "com volume estimado de \(Fmt.number(volumeML, decimals: 1)) mL (A x B x C x 0,52)"
    }

    /// A frase para o laudo.
    var sentence: String { "Hematoma medindo \(measures)." }

    /// Aviso para quem mediu; não vai para o laudo.
    var warning: String? {
        guard let angle = smallestAngleDegrees, !isRoughlyPerpendicular else { return nil }
        return "Atenção: duas das medidas formam só \(Fmt.number(angle, decimals: 0))°; a fórmula pede três eixos "
            + "perpendiculares entre si, com o terceiro em outro plano."
    }

    var summary: String { sentence + (warning.map { " " + $0 } ?? "") }
}

enum Side: String, Equatable, Sendable {
    case left = "para a esquerda"
    case right = "para a direita"
    case indeterminate = "sem lado definido"
}

/// Desvio da linha média: distância do septo pelúcido à linha média ideal.
struct MidlineShiftResult: Equatable, Sendable {
    var shiftMM: Double
    var side: Side

    var summary: String {
        if shiftMM < 0.5 { return "Sem desvio mensurável das estruturas da linha média." }
        return "Desvio das estruturas da linha média de \(Fmt.mm(shiftMM)) \(side.rawValue)."
    }
}

/// Posição das tonsilas cerebelares em relação à linha de McRae, do básion ao opístio.
struct TonsilResult: Equatable, Sendable {
    /// Quanto a ponta da tonsila passa da linha para baixo, em milímetros; negativo se está acima.
    var descentMM: Double
    /// O ponto está embaixo (ou em cima) da linha, e não do prolongamento dela?
    var isBeneath = true

    /// "7,0 mm abaixo".
    var value: String {
        abs(descentMM) < 0.5 ? "no nível" : "\(Fmt.mm(abs(descentMM))) \(descentMM > 0 ? "abaixo" : "acima")"
    }

    var isDescended: Bool { descentMM >= 0.5 }

    var warning: String? {
        isBeneath ? nil : "Atenção: o ponto não está sob a linha; a distância foi medida ao prolongamento dela."
    }
}

/// A média dos pixels de uma área desenhada e, com outra área do outro lado, a comparação entre as duas.
struct AreaResult: Equatable, Sendable {
    enum Quantity: Equatable, Sendable {
        /// TC, em unidades Hounsfield.
        case density
        /// Mapa de ADC. `scale` leva o valor do mapa a 10-3 mm²/s; `nil` se não se sabe a unidade em que o aparelho o gravou.
        case adc(scale: Double?)
        /// As outras séries de RM e os mapas de perfusão: o número, sozinho, não diz nada; vale a razão entre os dois lados.
        case signal, map
    }

    var quantity: Quantity
    var mean: Double
    /// A média da área do lado contralateral, se foi desenhada.
    var opposite: Double? = nil

    /// A média de uma área pequena demais, ou fora da imagem, não existe: vem zero sem desvio, ou um valor que não é número.
    static func isReal(mean: Double, deviation: Double) -> Bool { mean.isFinite && deviation.isFinite && (mean != 0 || deviation != 0) }

    var title: String {
        switch quantity {
        case .density: return "Densidade média"
        case .adc: return "ADC médio"
        case .signal: return "Sinal médio"
        case .map: return "Valor médio"
        }
    }

    private var ratio: String? { opposite.flatMap { abs($0) > 1e-9 ? Fmt.number(mean / $0, decimals: 2) : nil } }

    /// Para pôr no meio da frase ditada; `nil` se o número, sozinho, não diz nada.
    var fragment: String? {
        switch quantity {
        case .density:
            func hu(_ value: Double) -> String { "\(Int(value.rounded())) UH" }
            let own = "densidade média de \(hu(mean))"
            return opposite.map { "\(own) (\(hu($0)) no lado contralateral)" } ?? own
        case .adc(let scale?):
            // "10-3" sem sobrescrito: o sinal de menos sobrescrito some em algumas fontes de laudo.
            let own = "ADC médio de \(Fmt.number(mean * scale, decimals: 2)) x 10-3 mm²/s"
            guard let opposite else { return own }
            let other = "\(Fmt.number(opposite * scale, decimals: 2)) no lado contralateral"
            return ratio.map { "\(own) (\(other); razão de \($0))" } ?? "\(own) (\(other))"
        case .adc(nil), .signal, .map:
            return ratio.map { "razão de \($0) em relação ao lado contralateral" }
        }
    }

    var summary: String {
        func plain(_ value: Double) -> String { Fmt.number(value, decimals: abs(value) < 10 ? 2 : 0) }
        switch quantity {
        case .density, .adc(.some):
            return (fragment ?? "") + "."
        case .adc(nil), .signal, .map:
            let own = "\(title) de \(plain(mean))" + (quantity == .adc(scale: nil) ? ", na unidade do aparelho, que não reconheci" : "")
            guard let opposite else { return "\(own). Desenhe outra área igual no lado contralateral e aperte G: sai a razão entre as duas." }
            let both = "\(own); no lado contralateral, \(plain(opposite))."
            return ratio.map { "\(both) Razão de \($0)." } ?? both
        }
    }

    /// O fator que leva o mapa a 10-3 mm²/s, pela mediana dele. Os aparelhos gravam em 10-6 (o mais comum), 10-5, 10-3 ou 1 mm²/s, e o
    /// encéfalo tem cerca de 0,8 x 10-3 mm²/s.
    static func adcScale(median: Double) -> Double? {
        [0.001, 0.01, 1, 1000].first { (0.3...3).contains(median * $0) }
    }

    /// Quanto falta, em mm, para duas áreas serem o mesmo lugar dos dois lados, pelos centros delas e pelo meio da cabeça (x do paciente);
    /// `nil` se são lugares diferentes, como quando uma delas está na linha média. A cabeça nunca está de todo reta.
    static func mirrorGap(_ a: Vec3, _ b: Vec3, middle: Double) -> Double? {
        let gap = b - a, width = abs(gap.x), offset = abs((a.x + b.x) / 2 - middle), across = (gap.y * gap.y + gap.z * gap.z).squareRoot()
        return isMirrored(width: width, offset: offset, along: across) ? offset + across : nil
    }

    /// Quem desenha não acerta o espelho exato. `width`: de uma área à outra; `offset`: o quanto o meio entre elas foge do meio da cabeça;
    /// `along`: o quanto uma está mais à frente que a outra. Em mm.
    static func isMirrored(width: Double, offset: Double, along: Double) -> Bool {
        width >= 15 && offset <= max(6, 0.3 * width) && along <= 30
    }

    /// A coluna do meio da cabeça na altura de `row`, pelas bordas dela em algumas linhas da imagem; `nil` se não se acham as bordas.
    static func middleColumn(_ samples: [Float], width: Int, row: Int, isCT: Bool) -> Double? {
        guard width >= 20, samples.count >= width else { return nil }
        let last = samples.count / width - 1, center = min(max(row, 0), last)
        let rows = max(0, center - 3)...min(last, center + 3)
        // Na TC, tudo que não é ar. Nas outras, 15 % do sinal dos tecidos: o fundo da RM tem ruído.
        var limit: Float = -300
        if !isCT {
            let values = samples[(rows.lowerBound * width)..<((rows.upperBound + 1) * width)].sorted()
            limit = max(0, 0.15 * values[values.count * 9 / 10])
        }
        // Uma borda são cinco pixels seguidos: um pixel solto de ruído não conta.
        func edge(_ row: Int, _ columns: [Int]) -> Int? {
            var run = 0
            for column in columns {
                run = samples[row * width + column] > limit ? run + 1 : 0
                if run == 5 { return column }
            }
            return nil
        }
        let columns = Array(0..<width), backwards = Array(columns.reversed())
        let middles = rows.compactMap { row -> Double? in
            guard let left = edge(row, columns), let right = edge(row, backwards) else { return nil }
            return Double(left + right) / 2
        }.sorted()
        return middles.isEmpty ? nil : middles[middles.count / 2]
    }
}

enum NeuroMeasures {
    /// Duas linhas no mesmo corte: a menor é a largura dos cornos frontais, a
    /// maior é o diâmetro interno do crânio.
    static func evans(_ first: Segment, _ second: Segment) throws -> EvansResult {
        let a = first.lengthMM, b = second.lengthMM
        guard a > 1e-6, b > 1e-6 else { throw MeasureError.degenerate }
        return EvansResult(hornsMM: min(a, b), skullMM: max(a, b))
    }

    /// Quatro linhas no corte sagital médio: a mais longa é o diâmetro anteroposterior do corpo caloso,
    /// as outras três são as espessuras.
    static func callosalIndex(_ segments: [Segment]) throws -> CallosalIndexResult {
        guard segments.count == 4 else { throw MeasureError.needsFourLines(found: segments.count) }
        let lengths = segments.map(\.lengthMM).sorted()
        guard lengths[0] > 1e-6 else { throw MeasureError.degenerate }
        return CallosalIndexResult(lengthMM: lengths[3], thicknessesMM: Array(lengths[0..<3]))
    }

    /// Os três eixos do hematoma. A ordem é a do laudo: os dois do mesmo corte (A, o maior) e o do outro plano (C).
    static func hematoma(a: Segment, b: Segment, c: Segment) throws -> HematomaResult {
        guard min(a.lengthMM, b.lengthMM, c.lengthMM) > 1e-6 else { throw MeasureError.degenerate }
        let angles = [Geometry.acuteAngle(a, b), Geometry.acuteAngle(a, c), Geometry.acuteAngle(b, c)].compactMap { $0 }
        return HematomaResult(aMM: a.lengthMM, bMM: b.lengthMM, cMM: c.lengthMM, smallestAngleDegrees: angles.min())
    }

    /// `midline`: linha entre as inserções anterior e posterior da foice.
    /// `septum`: ponto no septo pelúcido. O lado vem do eixo x do paciente (LPS:
    /// x cresce para a esquerda do paciente).
    static func midlineShift(midline: Segment, septum: Vec3) throws -> MidlineShiftResult {
        guard let (distance, foot) = Geometry.pointToLine(septum, through: midline.start, and: midline.end) else {
            throw MeasureError.degenerate
        }
        let dx = (septum - foot).x
        let side: Side
        if abs(dx) < 0.25 || abs(dx) < 0.5 * distance {
            side = .indeterminate
        } else {
            side = dx > 0 ? .left : .right
        }
        return MidlineShiftResult(shiftMM: distance, side: side)
    }

    /// A distância da ponta da tonsila à linha de McRae, no sagital (z do paciente cresce para cima).
    static func tonsils(mcRae: Segment, tip: Vec3) throws -> TonsilResult {
        guard let (distance, foot) = Geometry.pointToLine(tip, through: mcRae.start, and: mcRae.end) else { throw MeasureError.degenerate }
        let direction = mcRae.end - mcRae.start, along = (foot - mcRae.start).dot(direction) / direction.dot(direction)
        let slack = 5 / mcRae.lengthMM
        return TonsilResult(descentMM: (tip - foot).z > 0 ? -distance : distance, isBeneath: (-slack...1 + slack).contains(along))
    }
}
