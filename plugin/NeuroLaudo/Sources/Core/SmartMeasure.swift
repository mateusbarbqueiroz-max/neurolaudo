//  NeuroLaudo — "Medir": reconhece a medida pelo que foi desenhado e calcula o tamanho de lesão
//  e a estenose carotídea. Cálculo puro.

import Foundation

/// O que as linhas de um corte devem ser. Só os casos claros: na dúvida, `nil`, e o usuário escolhe.
enum MeasureGuess: Equatable, Sendable {
    case midline, evans, callosal, lesion, cobb, tonsils

    /// `lines` e `points`: o que há em uma imagem, em coordenadas do paciente, com o centro dela em `middle`. `regions`: as do exame.
    static func of(_ lines: [Segment], points: [Vec3] = [], plane: ImagePlane?, regions: [StudyRegion] = [], middle: Vec3? = nil) -> MeasureGuess? {
        let byLength = lines.sorted { $0.lengthMM > $1.lengthMM }, isSpine = regions.contains(.spine)
        guard let longest = byLength.first, longest.lengthMM > 1e-6 else { return nil }
        let isMidline = isAlongTheMiddle(longest, middle) && plane != .sagittal && !(isSpine && plane == .coronal)
        if points.count == 1 {
            guard lines.count == 1 else { return nil }
            if plane == .sagittal { return isForamenMagnum(longest) && isTonsil(points[0], longest) ? .tonsils : nil }
            // Um ponto solto perto de uma lesão não faz dela a linha média, que é longa.
            return longest.lengthMM < 60 ? .lesion : (isMidline ? .midline : nil)
        }
        guard points.isEmpty else { return nil }
        switch lines.count {
        case 1:
            // Uma linha do tamanho da foice ou do crânio, sozinha: falta o ponto do septo ou a outra linha. Ao lado, é uma coleção.
            return longest.lengthMM < 100 || (longest.lengthMM < 160 && plane != .sagittal && !isNearTheMiddle(longest, middle)) ? .lesion : nil
        case 2:
            let shorter = byLength[1]
            let angle = Geometry.acuteAngle(longest, shorter) ?? 0
            if plane == .sagittal, isForamenMagnum(longest), angle >= 60, isOnOneSide(shorter, of: longest),
               isTonsil(tip(of: shorter, from: longest), longest), isSpine || isLow(longest, middle, regions) { return .tonsils }
            if isSpine, plane == .coronal || plane == .sagittal, areEndplates(longest, shorter, angle: angle) { return .cobb }
            let isTransverse = abs((longest.end - longest.start).x) >= 0.85 * longest.lengthMM
            // Cornos frontais e crânio: duas linhas transversais e paralelas, no plano axial. Os caudados são mais estreitos que isso.
            if longest.lengthMM >= 70, isTransverse, angle <= 25, (0.16...0.75).contains(shorter.lengthMM / longest.lengthMM),
               plane != .sagittal {
                return .evans
            }
            // Linha média e uma linha curta que sai dela até o septo. Os diâmetros de uma lesão grande se cruzam.
            if longest.lengthMM >= 90, isMidline, angle >= 45, shorter.lengthMM <= 20 || (shorter.lengthMM <= 40 && isOnOneSide(shorter, of: longest)) {
                return .midline
            }
            return longest.lengthMM < 160 && LesionResult.areTogether(longest, shorter) ? .lesion : nil
        case 4:
            return plane == .sagittal && (35...110).contains(longest.lengthMM) && byLength[1].lengthMM <= 30 ? .callosal : nil
        default:
            return nil
        }
    }

    /// Uma linha de frente para trás ou de cima para baixo, perto do meio da cabeça.
    private static func isAlongTheMiddle(_ line: Segment, _ middle: Vec3?) -> Bool {
        abs((line.end - line.start).x) <= 0.5 * line.lengthMM && isNearTheMiddle(line, middle)
    }

    /// O meio da cabeça fica perto do zero da mesa ou do centro da imagem. A tábua óssea fica a mais de 5 cm dele.
    private static func isNearTheMiddle(_ line: Segment, _ middle: Vec3?) -> Bool {
        let x = Geometry.center([line]).x
        return min(abs(x), middle.map { abs(x - $0.x) } ?? .infinity) <= 35
    }

    /// Em um exame só de crânio, o forame magno fica na metade de baixo da imagem; uma linha deitada no alto é da convexidade.
    private static func isLow(_ line: Segment, _ middle: Vec3?, _ regions: [StudyRegion]) -> Bool {
        guard regions.contains(.brain), let middle else { return true }
        return Geometry.center([line]).z <= middle.z + 30
    }

    /// A ponta da tonsila: as mais altas ficam a menos de 12 mm da linha, e as mais baixas chegam a C2 ou C3.
    private static func isTonsil(_ tip: Vec3, _ line: Segment) -> Bool {
        (try? NeuroMeasures.tonsils(mcRae: line, tip: tip)).map { (-12...45).contains($0.descentMM) } ?? false
    }

    /// A ponta de uma linha mais longe de outra.
    private static func tip(of line: Segment, from other: Segment) -> Vec3 {
        func distance(_ point: Vec3) -> Double { Geometry.pointToLine(point, through: other.start, and: other.end)?.distance ?? 0 }
        return distance(line.start) >= distance(line.end) ? line.start : line.end
    }

    /// Há duas linhas que podem ser de platôs? Então uma a mais não é uma lesão ao lado.
    static func hasEndplates(_ lines: [Segment]) -> Bool { lines.filter(isLying).count >= 2 }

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
        isLying(first) && isLying(second) && (Geometry.gap(first, second) >= 5 || angle < 45)
    }

    private static func isLying(_ line: Segment) -> Bool { line.lengthMM >= 15 && abs(line.end.z - line.start.z) <= 0.87 * line.lengthMM }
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

    /// A folga, em milímetros, entre linhas que deviam se cruzar: um corte de 5 mm com intervalo.
    static let slackMM = 7.0

    /// Até onde, a partir do centro destas linhas, em milímetros, outra medida ainda é da mesma lesão: duas lesões separadas têm os
    /// centros mais longe que o raio da maior.
    static func reach(_ lines: [Segment]) -> Double { max(slackMM, (lines.map(\.lengthMM).max() ?? 0) / 2) }

    /// Duas linhas do mesmo corte são da mesma lesão? Os diâmetros se cruzam ou, em uma lesão irregular, passam perto.
    static func areTogether(_ a: Segment, _ b: Segment) -> Bool { Geometry.gap(a, b) <= max(3, max(a.lengthMM, b.lengthMM) / 4) }

    /// Das linhas de um corte, as da lesão em que está a de número `chosen`: a que a cruza ou, sem nenhuma, a que passa perto. `nil` se
    /// não dá para saber.
    static func group(of chosen: Int, in lines: [Segment]) -> [Int]? {
        let near = lines.indices.filter { $0 != chosen && areTogether(lines[$0], lines[chosen]) }
        guard near.count > 1 else { return [chosen] + near }
        let crossing = near.filter { Geometry.gap(lines[$0], lines[chosen]) <= 0.5 && (Geometry.acuteAngle(lines[$0], lines[chosen]) ?? 0) >= 45 }
        return crossing.count == 1 ? [chosen] + crossing : nil
    }

    /// Dois diâmetros, em planos diferentes, passam um pelo outro? O meio de cada um cai na altura do outro, qualquer que seja o corte em
    /// que os do axial foram medidos.
    static func passThrough(_ a: Segment, _ b: Segment) -> Bool {
        let u = (a.end - a.start) * (1 / a.lengthMM), v = (b.end - b.start) * (1 / b.lengthMM)
        let between = Geometry.center([b]) - Geometry.center([a]), across = u.cross(v)
        guard abs(between.dot(u)) <= a.lengthMM / 2 + slackMM, abs(between.dot(v)) <= b.lengthMM / 2 + slackMM else { return false }
        return across.length < 1e-6 || abs(between.dot(across)) / across.length <= reach([a, b])
    }

    /// Estas linhas novas completam a lesão, em vez de medir outra? Completam se são o eixo que cruza o dela no mesmo corte ou se passam
    /// por ela em outro plano (a altura); no máximo três eixos, dois por plano. `isMeasured`: a lesão já tinha sido medida, e perto dela
    /// pode haver outra.
    static func completes(_ known: [Axis], with new: [Axis], isMeasured: Bool = true) -> Bool {
        guard !known.isEmpty, !new.isEmpty, known.count + new.count <= 3 else { return false }
        return new.allSatisfy { one in
            guard known.allSatisfy({ (Geometry.acuteAngle($0.line, one.line) ?? 0) >= 45 }) else { return false }
            let beside = known.filter { MeasurePlace.areParallel($0.normal, one.normal) }
            guard beside.count <= 1, known.allSatisfy({ MeasurePlace.areParallel($0.normal, one.normal) || passThrough($0.line, one.line) }) else { return false }
            return beside.first.map { other in
                let depth = abs((Geometry.center([one.line]) - Geometry.center([other.line])).dot(other.normal))
                return depth <= 3 && (isMeasured ? Geometry.gap(other.line, one.line) <= 3 : areTogether(other.line, one.line))
            } ?? true
        }
    }

    /// As três destas linhas que podem ser os eixos de uma lesão: quase perpendiculares, e cada uma passa pelas outras. `nil` se não há, ou
    /// se há mais de um jeito de juntá-las.
    static func onlyAxes(in lines: [Axis]) -> [Int]? {
        guard (3...8).contains(lines.count) else { return nil }
        var found: [[Int]] = []
        for i in lines.indices {
            for j in lines.indices where j > i {
                for k in lines.indices where k > j && areAxes([lines[i], lines[j], lines[k]]) { found.append([i, j, k]) }
            }
        }
        return found.count == 1 ? found[0] : nil
    }

    private static func areAxes(_ axes: [Axis]) -> Bool {
        areOne(axes) && axes.indices.allSatisfy { i in axes.indices.allSatisfy { $0 <= i || (Geometry.acuteAngle(axes[i].line, axes[$0].line) ?? 0) >= 45 } }
    }

    /// Estas linhas passam umas pelas outras?
    static func areOne(_ axes: [Axis]) -> Bool {
        axes.indices.allSatisfy { i in
            axes.indices.allSatisfy { j in
                j <= i || (MeasurePlace.areParallel(axes[i].normal, axes[j].normal) ? areTogether(axes[i].line, axes[j].line)
                    : passThrough(axes[i].line, axes[j].line))
            }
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
    /// Mais longe uma da outra que isto, de um lado ao outro, as duas linhas não são da mesma carótida.
    static let sameSideMM = 35.0

    var lumenMM: Double
    var distalMM: Double
    /// `nil` se a estenose está perto demais do meio para saber, ou se a imagem não diz onde está no paciente.
    var side: BrainSide?
    /// A linha maior está abaixo da menor: não é a carótida distal.
    var isDistalBelow: Bool

    /// A linha menor é a luz residual; a maior, a carótida distal. `isPlaced`: a imagem diz onde está no paciente.
    init(_ first: Segment, _ second: Segment, isPlaced: Bool = true) throws {
        let (lumen, distal) = first.lengthMM <= second.lengthMM ? (first, second) : (second, first)
        guard lumen.lengthMM > 1e-6 else { throw MeasureError.degenerate }
        lumenMM = lumen.lengthMM
        distalMM = distal.lengthMM
        // LPS: x cresce para a esquerda do paciente; z, para cima.
        let x = Geometry.center([lumen]).x
        side = !isPlaced || abs(x) < Self.sideMarginMM ? nil : (x > 0 ? .left : .right)
        isDistalBelow = isPlaced && Geometry.center([distal]).z < Geometry.center([lumen]).z - 3
    }

    static func areSameCarotid(_ a: Segment, _ b: Segment) -> Bool { abs(Geometry.center([a]).x - Geometry.center([b]).x) <= sameSideMM }

    /// Distingue a frase de cada carótida no texto do exame.
    var number: Int { side == .right ? 1 : (side == .left ? 2 : 3) }

    var placeNote: String? {
        isDistalBelow ? "Atenção: a linha maior está abaixo da menor. No NASCET, a carótida distal é a de cima, depois do bulbo." : nil
    }

    /// O que quem mediu precisa conferir; não vai para o laudo.
    var warning: String? {
        let notes = [suggestsNearOcclusion ? summary : nil, placeNote].compactMap { $0 }
        return notes.isEmpty ? nil : notes.joined(separator: "\n")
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
