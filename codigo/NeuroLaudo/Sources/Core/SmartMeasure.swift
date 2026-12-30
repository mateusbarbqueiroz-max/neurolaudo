//  NeuroLaudo — "Medir": reconhece a medida pelo que foi desenhado e calcula o tamanho de lesão
//  e a estenose carotídea. Cálculo puro.

import Foundation

/// O que as linhas de um corte devem ser. Só os casos claros: na dúvida, `nil`, e o usuário escolhe.
enum MeasureGuess: Equatable, Sendable {
    case midline, evans, callosal, lesion, cobb, tonsils

    /// `lines` e `points`: o que há em uma imagem, em coordenadas do paciente. `isSpine`: o exame inclui a coluna.
    static func of(_ lines: [Segment], points: Int, plane: ImagePlane?, isSpine: Bool = false) -> MeasureGuess? {
        let byLength = lines.sorted { $0.lengthMM > $1.lengthMM }
        guard let longest = byLength.first, longest.lengthMM > 1e-6 else { return nil }
        if points == 1 {
            guard lines.count == 1 else { return nil }
            guard plane == .sagittal else { return .midline }
            return isForamenMagnum(longest) ? .tonsils : nil
        }
        guard points == 0 else { return nil }
        switch lines.count {
        case 1:
            // Uma linha do tamanho da foice, sozinha: falta o ponto do septo.
            return longest.lengthMM >= 100 ? nil : .lesion
        case 2:
            let shorter = byLength[1]
            let angle = Geometry.acuteAngle(longest, shorter) ?? 0
            if plane == .sagittal, isForamenMagnum(longest), angle >= 60, isOnOneSide(shorter, of: longest) { return .tonsils }
            if isSpine, plane == .coronal || plane == .sagittal, areEndplates(longest, shorter, angle: angle) { return .cobb }
            let direction = longest.end - longest.start
            let isTransverse = abs(direction.x) >= 0.85 * longest.lengthMM
            let isAnteroposterior = abs(direction.y) >= 0.85 * longest.lengthMM
            // Cornos frontais e crânio: duas linhas transversais e paralelas, no plano axial.
            if longest.lengthMM >= 70, isTransverse, angle <= 25, (0.1...0.75).contains(shorter.lengthMM / longest.lengthMM),
               plane != .sagittal {
                return .evans
            }
            // Linha média e uma linha curta até o septo.
            if longest.lengthMM >= 90, isAnteroposterior, angle >= 45, shorter.lengthMM <= 40 { return .midline }
            return longest.lengthMM >= 160 ? nil : .lesion
        case 3:
            return .lesion
        case 4:
            return plane == .sagittal && (35...110).contains(longest.lengthMM) && byLength[1].lengthMM <= 30 ? .callosal : nil
        default:
            return nil
        }
    }

    /// Do básion ao opístio há uns 35 mm, quase na horizontal.
    private static func isForamenMagnum(_ line: Segment) -> Bool {
        (20...60).contains(line.lengthMM) && abs((line.end - line.start).y) >= 0.7 * line.lengthMM
    }

    /// A linha curta sai da longa para um lado só, em "T"? Os dois diâmetros de uma lesão se cruzam.
    private static func isOnOneSide(_ shorter: Segment, of longest: Segment) -> Bool {
        let ends = [shorter.start, shorter.end].compactMap { Geometry.pointToLine($0, through: longest.start, and: longest.end)?.distance }
        guard ends.count == 2, let near = ends.min(), Geometry.gap(shorter, longest) <= 3 else { return false }
        return near <= min(3, 0.25 * shorter.lengthMM)
    }

    /// Uma linha em cada platô: mais deitadas que em pé, do tamanho de um corpo vertebral ou maiores, e separadas. Os diâmetros de uma
    /// lesão se cruzam, perto de 90°; as linhas dos platôs só se cruzam se prolongadas, e em um ângulo menor.
    private static func areEndplates(_ first: Segment, _ second: Segment, angle: Double) -> Bool {
        let isLying = [first, second].allSatisfy { line in
            line.lengthMM >= 15 && abs(line.end.z - line.start.z) <= 0.87 * line.lengthMM
        }
        return isLying && (Geometry.gap(first, second) >= 5 || angle < 45)
    }
}

/// O que é um ângulo desenhado com as ferramentas do IsiX: Ângulo (três pontos) ou Ângulo de Cobb (duas linhas).
enum AngleGuess: Equatable, Sendable {
    /// `other`: só o número, sem dizer de quê.
    case callosal, cobb, other

    static func of(isTwoLines: Bool, degrees: Double, plane: ImagePlane?, regions: [StudyRegion]) -> AngleGuess {
        let isHead = regions.contains(.brain), isSpine = regions.contains(.spine)
        if plane == .coronal, isHead, !(isTwoLines && isSpine) { return .callosal }
        if isTwoLines { return isHead && !isSpine ? .other : .cobb }
        // Três pontos no coronal da coluna: as linhas dos platôs prolongadas até se cruzarem. No sagital há outros ângulos.
        return isSpine && plane == .coronal && degrees < 90 ? .cobb : .other
    }
}

/// O tamanho de uma lesão, por um a três diâmetros.
struct LesionResult: Equatable, Sendable {
    /// Uma linha desenhada e a perpendicular à imagem em que ela está.
    typealias Axis = (line: Segment, normal: Vec3)

    /// Em milímetros, na ordem do laudo.
    var diametersMM: [Double]
    var smallestAngleDegrees: Double?

    /// Um ou dois diâmetros vão do maior ao menor. Com três, a ordem é a de quem chama: os dois do mesmo corte e
    /// o do outro plano.
    init(segments: [Segment]) throws {
        guard (1...3).contains(segments.count), segments.allSatisfy({ $0.lengthMM > 1e-6 }) else { throw MeasureError.degenerate }
        let lengths = segments.map(\.lengthMM)
        diametersMM = lengths.count == 3 ? lengths : lengths.sorted(by: >)
        var angles: [Double] = []
        for i in segments.indices { for j in segments.indices where j > i { angles += [Geometry.acuteAngle(segments[i], segments[j])].compactMap { $0 } } }
        smallestAngleDegrees = angles.min()
    }

    /// "2,3 x 1,8 cm": o que se cola depois de "medindo".
    var fragment: String { diametersMM.map { Fmt.number($0 / 10, decimals: 1) }.joined(separator: " x ") + " cm" }

    /// Volume pelo elipsoide, só com três diâmetros.
    var volumeML: Double? {
        diametersMM.count == 3 ? diametersMM.reduce(1) { $0 * $1 / 10 } * HematomaResult.factor : nil
    }

    var warning: String? {
        guard let angle = smallestAngleDegrees, angle < 70 else { return nil }
        return "Atenção: duas das medidas formam só \(Fmt.number(angle, decimals: 0))°; os diâmetros devem ser perpendiculares entre si."
    }

    /// Até onde, a partir do centro destas linhas, em milímetros, outra medida ainda é da mesma lesão: duas lesões separadas têm os
    /// centros mais longe que o raio da maior. O mínimo é um corte de 5 mm com intervalo.
    static func reach(_ lines: [Segment]) -> Double { max(7, (lines.map(\.lengthMM).max() ?? 0) / 2) }

    /// Estas linhas novas completam a lesão já medida, em vez de medir outra? Completam se são o eixo que cruza o dela no mesmo corte
    /// ou se passam por ela em outro plano (a altura); no máximo três eixos, dois por plano.
    static func completes(_ known: [Axis], with new: [Axis]) -> Bool {
        guard !known.isEmpty, !new.isEmpty, known.count + new.count <= 3 else { return false }
        let center = Geometry.center(known.map(\.line)), reach = reach(known.map(\.line))
        return new.allSatisfy { one in
            guard known.allSatisfy({ (Geometry.acuteAngle($0.line, one.line) ?? 0) >= 45 }) else { return false }
            let beside = known.filter { MeasurePlace.areParallel($0.normal, one.normal) }
            guard beside.isEmpty else { return beside.count == 1 && Geometry.gap(beside[0].line, one.line) <= 3 }
            return (Geometry.center([one.line]) - center).length <= reach
        }
    }

    /// A frase; com `number`, a que vale quando o exame tem mais de uma lesão.
    func styled(number: Int? = nil) -> [ClinicStyle: String] {
        let name = number.map { "Lesão \($0)" } ?? "Lesão"
        return [.sabin: "\(name) medindo \(fragment).", .dfStar: "\(name): medindo \(fragment)."]
    }
}

/// Onde uma medida numerada (lesão ou curvatura) foi feita: diz se outra é a mesma, refeita depois de apagada.
struct MeasurePlace: Equatable, Sendable {
    var center: Vec3
    /// Até esta distância do centro, em milímetros, outra medida é a mesma.
    var reach: Double
    /// A série em que a primeira linha foi desenhada; `nil` no MPR.
    var series: String? = nil
    /// A perpendicular à imagem dessa linha.
    var normal: Vec3
    /// O plano também conta: a escoliose do coronal e a cifose do sagital têm os mesmos níveis.
    var isPlanar = false

    func isSame(as other: MeasurePlace) -> Bool {
        (other.center - center).length <= max(reach, other.reach) && (!isPlanar || Self.areParallel(normal, other.normal))
    }

    static func areParallel(_ a: Vec3, _ b: Vec3) -> Bool { abs(a.dot(b)) > 0.9 }
}

/// Estenose da carótida interna pelo critério NASCET: (B - A) / B, em que A é a menor luz e B é a carótida interna
/// distal normal, depois do bulbo, onde as paredes são paralelas.
struct NascetResult: Equatable, Sendable {
    enum Grade: Equatable, Sendable { case none, mild, moderate, severe }

    /// Limites sugeridos de suboclusão em angio-TC (Bartlett et al., 2006).
    static let nearOcclusionLumenMM = 1.3
    static let nearOcclusionDistalMM = 3.5
    /// Mais perto do meio que isto, em milímetros, o lado não é dito.
    static let sideMarginMM = 10.0

    var lumenMM: Double
    var distalMM: Double
    /// `nil` se a estenose está perto demais do meio para saber.
    var side: BrainSide?

    /// A linha menor é a luz residual; a maior, a carótida distal.
    init(_ first: Segment, _ second: Segment) throws {
        let (lumen, distal) = first.lengthMM <= second.lengthMM ? (first, second) : (second, first)
        guard lumen.lengthMM > 1e-6 else { throw MeasureError.degenerate }
        lumenMM = lumen.lengthMM
        distalMM = distal.lengthMM
        // LPS: x cresce para a esquerda do paciente.
        let x = (lumen.start.x + lumen.end.x) / 2
        side = abs(x) < Self.sideMarginMM ? nil : (x > 0 ? .left : .right)
    }

    /// Porcentagem inteira, a mesma que decide a categoria.
    var percent: Int { Int(((1 - lumenMM / distalMM) * 100).rounded()) }

    var grade: Grade {
        switch percent {
        case ..<1: return .none
        case ..<50: return .mild
        case ..<70: return .moderate
        default: return .severe
        }
    }

    /// Luz mínima com a carótida distal fina: pode ser suboclusão, em que a porcentagem não vale.
    var suggestsNearOcclusion: Bool { lumenMM <= Self.nearOcclusionLumenMM && distalMM <= Self.nearOcclusionDistalMM }

    private var sizes: String { "menor luz de \(Fmt.mm(lumenMM)) e calibre distal de \(Fmt.mm(distalMM))" }

    func sentences() -> [ClinicStyle: String] {
        let sideName = side?.rawValue ?? "___"
        if suggestsNearOcclusion {
            let text = "estenose acentuada na bifurcação carotídea, com \(sizes), reduzido; porcentagem pelo critério NASCET não aplicável"
            return [.dfStar: "Artéria carótida interna \(sideName): \(text).",
                    .sabin: "Artéria carótida interna \(sideName) com \(text)."]
        }
        let category: String
        switch grade {
        case .none:
            return [.dfStar: "Artéria carótida interna \(sideName): sem estenose.",
                    .sabin: "Artéria carótida interna \(sideName) sem estenose."]
        case .mild: category = "menor que 50%"
        case .moderate: category = "entre 50-69%"
        case .severe: category = "entre 70-99%"
        }
        return [.dfStar: "Artéria carótida interna \(sideName): estenose \(category) na bifurcação carotídea pelo critério NASCET.",
                .sabin: "Estenose \(category) na bifurcação carotídea \(sideName) pelo critério NASCET."]
    }

    /// O que a tela mostra para conferir.
    var summary: String {
        var text = suggestsNearOcclusion
            ? "Menor luz de \(Fmt.mm(lumenMM)) com carótida distal de \(Fmt.mm(distalMM)): pode ser suboclusão (colapso distal), "
                + "em que a porcentagem não se calcula. Compare com o calibre da outra carótida interna."
            : "NASCET \(percent)%: \(sizes)."
        if side == nil { text += " Não consegui saber o lado: complete na frase." }
        return text
    }
}
