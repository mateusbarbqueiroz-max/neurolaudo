//  NeuroLaudo — autoteste das medidas dentro do IsiX de verdade.
//
//  Desenha, pelo kit, linhas e um ponto de tamanho conhecido na imagem aberta,
//  lê tudo de volta pelo mesmo caminho dos comandos de medida e compara com o
//  esperado. Apaga o que desenhou. Serve ao teste automático no servidor Mac:
//  o comando só existe quando o IsiX é aberto com `-NeuroLaudoAutoteste YES`.

import Foundation
import IsiXPluginKit

@MainActor enum SelfTest {
    static let settingsKey = "NeuroLaudoAutoteste"

    struct Check: Equatable, Sendable {
        var name: String
        var passed: Bool
        var detail: String

        var line: String { "autoteste \(name): \(passed ? "ok" : "FALHOU") (\(detail))" }
    }

    private static func near(_ value: Double?, _ expected: Double, tolerance: Double = 0.2) -> Bool {
        guard let value else { return false }
        return abs(value - expected) <= tolerance
    }

    private static func text(_ value: Double?) -> String {
        value.map { Fmt.number($0, decimals: 2) } ?? "sem valor"
    }

    /// Roda as conferências na imagem atual do visualizador.
    static func run(in viewer: IsiXViewer) throws -> [Check] {
        let geometry = try viewer.geometry()
        guard geometry.columnSpacing > 0, geometry.rowSpacing > 0 else {
            throw PluginFailure("Esta imagem não tem espaçamento de pixel; o autoteste precisa dele.")
        }
        var checks: [Check] = []
        var created: [IsiXROIID] = []

        // Posições dadas em milímetros a partir do canto da imagem.
        func pixel(_ xMM: Double, _ yMM: Double) -> IsiXPixelPoint {
            IsiXPixelPoint(x: xMM / geometry.columnSpacing, y: yMM / geometry.rowSpacing)
        }
        func addLine(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double) throws -> IsiXROI {
            let roi = try viewer.addROI(IsiXROIDraft(kind: .line, points: [pixel(x0, y0), pixel(x1, y1)], name: "autoteste"))
            created.append(roi.id)
            return roi
        }
        func clear() {
            for id in created { try? viewer.removeROI(id) }
            created.removeAll()
        }
        defer { clear() }

        // 1. Uma linha de 120 mm: o nosso comprimento e o que o próprio IsiX mede.
        let skull = try addLine(20, 60, 140, 60)
        let ours = try ViewerMeasures.lines(in: viewer).first { $0.roi.id == skull.id }?.segment.lengthMM
        let theirs = try viewer.statistics(of: skull.id).length
        checks.append(Check(name: "comprimento", passed: near(ours, 120) && near(theirs, 120),
                            detail: "NeuroLaudo \(text(ours)) mm, IsiX \(text(theirs)) mm, esperado 120,00"))

        // 2. Índice de Evans: 42 mm sobre 120 mm = 0,35.
        _ = try addLine(50, 40, 92, 40)
        let (first, second) = try ViewerMeasures.twoLines(in: viewer)
        let evans = try NeuroMeasures.evans(first.segment, second.segment)
        checks.append(Check(name: "Evans", passed: near(evans.index, 0.35, tolerance: 0.005),
                            detail: "índice \(text(evans.index)), esperado 0,35"))
        clear()

        // 3. Desvio da linha média: ponto a 6 mm da linha; a medida também rotula as marcas.
        _ = try addLine(100, 20, 100, 180)
        let point = try viewer.addROI(IsiXROIDraft(kind: .point, points: [pixel(106, 100)], name: "autoteste"))
        created.append(point.id)
        let drawn = try ViewerMeasures.drawing(in: viewer)
        let midline = try ViewerMeasures.midlineShift(drawn.lines, marks: drawn.points, in: viewer)
        let labelled = try viewer.rois().contains { $0.name == "Linha média" }
        checks.append(Check(name: "linha média", passed: midline.text.contains("6,0 mm") && labelled,
                            detail: midline.text + (labelled ? "" : " [marcas não rotuladas]")))
        clear()

        // 4. Hematoma: 40 x 30 mm nesta imagem e um terceiro eixo de 20 mm perpendicular a ela = 12,48 mL. As duas
        // janelas de verdade são testadas em `hematoma(front:context:)`.
        _ = try addLine(80, 100, 120, 100)
        _ = try addLine(100, 85, 100, 115)
        let (axisA, axisB) = try ViewerMeasures.twoLines(in: viewer)
        let across = Vec3(geometry.rowDirection).cross(Vec3(geometry.columnDirection))
        let axisC = Segment(start: axisA.segment.start, end: axisA.segment.start + across * 20)
        let hematoma = try NeuroMeasures.hematoma(a: axisA.segment, b: axisB.segment, c: axisC)
        checks.append(Check(name: "hematoma", passed: near(hematoma.volumeML, 12.48, tolerance: 0.05) && hematoma.isRoughlyPerpendicular,
                            detail: "volume \(text(hematoma.volumeML)) mL, esperado 12,48"))
        clear()

        // 5. Índice do corpo caloso: 70 mm de diâmetro e espessuras de 12, 6 e 10 mm = 0,40. Usa o comando inteiro,
        // que também rotula as linhas.
        _ = try addLine(20, 150, 90, 150)
        _ = try addLine(25, 140, 25, 152)
        _ = try addLine(55, 145, 55, 151)
        _ = try addLine(85, 140, 85, 150)
        let callosal = try ViewerMeasures.callosalIndex(try ViewerMeasures.lines(in: viewer), in: viewer)
        let callosalLabelled = try viewer.rois().contains { $0.name == "Corpo caloso (AP)" }
        checks.append(Check(name: "corpo caloso", passed: callosal.text.hasPrefix("Índice do corpo caloso: 0,40") && callosalLabelled,
                            detail: callosal.text + (callosalLabelled ? "" : " [marcas não rotuladas]")))
        clear()

        // 6. Ângulo: a ferramenta Ângulo, com lados de 50 mm que sobem 40 mm e se afastam 30 mm do vértice = 73,74°.
        let angle = try viewer.addROI(IsiXROIDraft(kind: .angle, points: [pixel(70, 60), pixel(100, 100), pixel(130, 60)], name: "autoteste"))
        created.append(angle.id)
        let mark = try ViewerMeasures.drawing(in: viewer).angles.first { $0.roi.id == angle.id }
        let opening = mark.flatMap { Geometry.opening($0.first, $0.second) }
        checks.append(Check(name: "ângulo", passed: near(opening, 73.74), detail: "\(text(opening))°, esperado 73,74"))
        clear()

        // 7. Tonsilas: uma linha de 35 mm e um ponto a 7 mm dela. O plano é o da imagem: o sagital é testado no MPR.
        _ = try addLine(80, 100, 115, 100)
        let tip = try viewer.addROI(IsiXROIDraft(kind: .point, points: [pixel(98, 107)], name: "autoteste"))
        created.append(tip.id)
        let foramen = try ViewerMeasures.drawing(in: viewer)
        let tonsils = try ViewerMeasures.tonsils(foramen.lines, marks: foramen.points, in: viewer)
        let tonsilsLabelled = Set(try viewer.rois().map(\.name)).isSuperset(of: ViewerMeasures.tonsilNames)
        checks.append(Check(name: "tonsilas", passed: tonsils.text.contains("7,0 mm") && tonsilsLabelled,
                            detail: tonsils.text + (tonsilsLabelled ? "" : " [marcas não rotuladas]")))
        clear()

        // 8. Área: a média que o IsiX dá e a dos mesmos pixels, contados aqui.
        let corners = [pixel(125, 90), pixel(141, 106)]
        let square = try viewer.addROI(IsiXROIDraft(kind: .rectangle, points: corners, name: "autoteste"))
        created.append(square.id)
        let counted = try mean(of: viewer.image(), from: corners[0], to: corners[1]), given = try viewer.statistics(of: square.id)
        let area = try ViewerMeasures.area(square, among: [], geometry: geometry, in: viewer)
        checks.append(Check(name: "área", passed: near(given.mean, counted ?? .nan, tolerance: max(1, given.standardDeviation / 5)),
                            detail: "\(area.text.replacingOccurrences(of: "\n", with: " ")) Contada aqui: \(text(counted))"))
        clear()

        // 9. Janela: aplicar e ler de volta, depois devolver a que estava.
        let before = try viewer.windowLevel()
        try viewer.setWindowLevel(IsiXWindowLevel(center: 600, width: 2800))
        let after = try viewer.windowLevel()
        try viewer.setWindowLevel(before)
        checks.append(Check(name: "janela", passed: near(after.center, 600, tolerance: 1) && near(after.width, 2800, tolerance: 1),
                            detail: "lida \(text(after.center))/\(text(after.width)), esperado 600/2800"))

        // 10. Texto para o laudo: as frases das medidas acima, na ordem do laudo, guardadas pelo exame da série.
        var book = ReportBook()
        book.record(ReportEntry(kind: .evans, sentence: evans.summary, styled: ClinicPhrases.evans(evans)))
        book.record(midline.entry ?? ReportEntry(kind: .midline, sentence: midline.text))
        book.record(ReportEntry(kind: .hematoma, sentence: hematoma.sentence, warning: hematoma.warning,
                                styled: ClinicPhrases.hematoma(hematoma)))
        if let entry = callosal.entry { book.record(entry) }
        let sentences = book.text(for: .sabin).components(separatedBy: "\n")
        let study = ReportCommands.study(of: viewer)
        let ordered = sentences.count == 4 && (sentences[0].hasPrefix("Desvio") || sentences[0].hasPrefix("Estruturas"))
            && sentences[1].hasPrefix("Hematoma") && sentences[2].hasPrefix("Índice de Evans")
            && sentences[3].hasPrefix("Índice do corpo caloso (1)")
        checks.append(Check(name: "texto para o laudo", passed: ordered && study != nil,
                            detail: "\(sentences.count) frases\(ordered ? " na ordem" : " FORA DE ORDEM"); "
                                + "exame da série \(study == nil ? "não identificado" : "identificado")"))

        return checks
    }

    /// A média dos pixels de um retângulo da imagem.
    private static func mean(of image: IsiXImage, from a: IsiXPixelPoint, to b: IsiXPixelPoint) -> Double? {
        guard let pixels = image.scalarPixels, a.x >= 0, a.y >= 0, Int(b.x) < pixels.width, Int(b.y) < pixels.height else { return nil }
        let values = (Int(a.y)..<Int(b.y)).flatMap { y in (Int(a.x)..<Int(b.x)).map { Double(pixels.samples[y * pixels.width + $0]) } }
        return values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
    }

    /// Roda e escreve o resultado no log do macOS. Devolve quantas conferências passaram.
    @discardableResult
    static func runAndLog(in viewer: IsiXViewer) -> (passed: Int, total: Int) {
        do {
            let checks = try run(in: viewer)
            for check in checks { PluginLog.note(check.line) }
            let passed = checks.filter(\.passed).count
            PluginLog.note("autoteste: \(passed) de \(checks.count) conferências passaram")
            return (passed, checks.count)
        } catch {
            PluginLog.note("autoteste interrompido: \(NeuroLaudoPlugin.describe(error))")
            return (0, 0)
        }
    }

    // MARK: hematoma em duas janelas

    /// O hematoma do fantoma de TC em dois planos (engine/scripts/make_phantom.py --hematoma): centro em coordenadas do
    /// paciente e os três diâmetros, em mm.
    private static let bloodCentre = Vec3(x: -35, y: 10, z: 85)
    private static let bloodDiameters = (x: 28.0, y: 20.0, z: 24.0)

    /// Mede o hematoma do fantoma como o usuário: dois eixos no axial e o terceiro no coronal, em outra janela. Se falta
    /// uma série na tela, só a abre; na chamada seguinte desenha as linhas (que ficam na tela) e mede. A série em que o
    /// IsiX guarda as marcas ("OsiriX ROI SR") não é imagem.
    static func hematoma(front: IsiXViewer, context: IsiXPluginContext) throws -> Check {
        let name = "hematoma em duas janelas"
        guard let study = ReportCommands.study(of: front) else { throw PluginFailure("Exame não identificado.") }
        let database = try context.database()
        let open = ProtocolCommands.openSeriesUIDs(context)
        let missing = try database.series(inStudy: study).filter {
            !open.contains($0.seriesInstanceUID) && !ProtocolCommands.nonImageModalities.contains(($0.modality ?? "").uppercased())
        }
        if !missing.isEmpty {
            for series in missing { try database.openViewer(forSeries: series.seriesInstanceUID) }
            return Check(name: name, passed: false, detail: "séries abertas agora: \(missing.count); chame de novo")
        }
        let viewers = ViewerMeasures.viewersOfSameStudy(as: front, among: try context.openViewers())
        func draw(_ from: Vec3, _ to: Vec3, in viewer: IsiXViewer) throws {
            let geometry = try viewer.geometry()
            _ = try viewer.addROI(IsiXROIDraft(kind: .line, points: [pixel(from, geometry), pixel(to, geometry)], name: "autoteste"))
        }
        for viewer in viewers {
            let count = try viewer.series().sliceCount
            var best = (slice: 0, distance: Double.infinity)
            for slice in 0..<count {
                let distance = abs(depth(of: bloodCentre, in: try viewer.geometry(slice: slice)))
                if distance < best.distance { best = (slice, distance) }
            }
            try viewer.setCurrentSlice(best.slice)
            for old in try viewer.rois() { try viewer.removeROI(old.id) }
            let centre = bloodCentre, half = bloodDiameters
            let isAxial = abs(normal(of: try viewer.geometry()).z) > 0.9
            if isAxial {
                try draw(centre - Vec3(x: half.x / 2, y: 0, z: 0), centre + Vec3(x: half.x / 2, y: 0, z: 0), in: viewer)
                try draw(centre - Vec3(x: 0, y: half.y / 2, z: 0), centre + Vec3(x: 0, y: half.y / 2, z: 0), in: viewer)
            } else {
                try draw(centre - Vec3(x: 0, y: 0, z: half.z / 2), centre + Vec3(x: 0, y: 0, z: half.z / 2), in: viewer)
            }
        }
        let outcome = try ViewerMeasures.hematoma(in: viewers)
        let expected = "Hematoma medindo 2,8 x 2,0 x 2,4 cm, com volume estimado de 7,0 mL"
        return Check(name: name, passed: outcome.text.hasPrefix(expected) && outcome.entry?.warning == nil,
                     detail: "\(viewers.count) janelas; \(outcome.text)")
    }

    private static func normal(of geometry: IsiXImageGeometry) -> Vec3 {
        Vec3(geometry.rowDirection).cross(Vec3(geometry.columnDirection))
    }

    private static func depth(of point: Vec3, in geometry: IsiXImageGeometry) -> Double {
        (point - Vec3(geometry.imagePosition)).dot(normal(of: geometry))
    }

    private static func pixel(_ point: Vec3, _ geometry: IsiXImageGeometry) -> IsiXPixelPoint {
        let offset = point - Vec3(geometry.imagePosition)
        return IsiXPixelPoint(x: offset.dot(Vec3(geometry.rowDirection)) / geometry.columnSpacing,
                              y: offset.dot(Vec3(geometry.columnDirection)) / geometry.rowSpacing)
    }

    static func runHematomaAndLog(front: IsiXViewer, context: IsiXPluginContext) {
        do {
            PluginLog.note(try hematoma(front: front, context: context).line)
        } catch {
            PluginLog.note("autoteste do hematoma interrompido: \(NeuroLaudoPlugin.describe(error))")
        }
    }
}
