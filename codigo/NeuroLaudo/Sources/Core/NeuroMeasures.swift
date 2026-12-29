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
    var isEnlarged: Bool { index > Self.threshold }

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
}
