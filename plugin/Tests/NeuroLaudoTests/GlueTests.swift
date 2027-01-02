import XCTest
import IsiXPluginKit
@testable import NeuroLaudo

/// O complemento ativado em um IsiX de imitação, com os auxiliares dos testes.
@MainActor final class Harness {
    let context = IsiXPluginContext()
    let presenter = SilentPresenter()
    let plugin = NeuroLaudoPlugin()
    let settings = MemoryStore()
    let desk = SilentDesk()
    private(set) var clock = Date(timeIntervalSince1970: 1_000_000)

    /// `selfTest`: ativa como o teste automático no servidor Mac (-NeuroLaudoAutoteste YES).
    init(selfTest: Bool = false, timing: AutoOpen.Timing = .immediate) throws {
        plugin.presenter = presenter
        plugin.settings = settings
        plugin.desk = desk
        plugin.autoOpenTiming = timing
        if selfTest { settings.set(true, forKey: SelfTest.settingsKey) }
        plugin.now = { [weak self] in self?.clock ?? Date() }
        desk.onClose = { [weak self] studies in
            guard let context = self?.context else { return }
            for viewer in context.stubViewers where studies.contains(viewer.stubSeries.studyInstanceUID ?? "") { context.stubClose(viewer) }
        }
        desk.onCloseWindow = { [weak self] place in
            guard let context = self?.context else { return }
            for viewer in context.stubViewers where viewer.stubSeries.seriesInstanceUID == place.series { context.stubClose(viewer) }
        }
        try plugin.activate(with: context)
    }

    /// Passa o tempo.
    func advance(_ seconds: TimeInterval) { clock = clock.addingTimeInterval(seconds) }

    /// Uma miniatura troca a série de uma janela.
    func replace(_ viewer: IsiXViewer, series: String, study: String) {
        viewer.stubSeries.seriesInstanceUID = series
        viewer.stubSeries.studyInstanceUID = study
        context.stubEmit(.viewerOpened(viewer.id), kind: .viewerOpened)
    }

    /// Executa um comando que não deve dar certo e devolve o aviso mostrado.
    func problem(_ id: String, viewer: IsiXViewer? = nil, file: StaticString = #filePath, line: UInt = #line) throws -> String {
        let before = presenter.shown.count, copied = presenter.copied.count
        try context.stubRun(id, viewer: viewer)
        XCTAssertEqual(presenter.shown.count, before + 1, file: file, line: line)
        let shown = try XCTUnwrap(presenter.shown.last, file: file, line: line)
        XCTAssertEqual(shown.style, .problem, shown.text, file: file, line: line)
        XCTAssertEqual(presenter.copied.count, copied, "um aviso de problema não mexe no que está copiado", file: file, line: line)
        return shown.text
    }

    /// Um recebimento que terminou, com uma imagem por série informada.
    func arrival(_ seriesByStudy: [(study: String, series: String)], fromNetwork: Bool = true, complete: Bool = true) -> IsiXEvent {
        let images = seriesByStudy.enumerated().map { index, item in
            IsiXDatabaseImage(stubSOP: "sop-\(index)", series: item.series, study: item.study)
        }
        let network = fromNetwork ? ["PACS": images.map(\.sopInstanceUID)] : [:]
        return .imagesAdded(IsiXImagesAdded(stubImages: images, byCallingAETitle: network, isComplete: complete))
    }

    func geometry(spacing: Double = 1, interval: Double = 5) -> IsiXImageGeometry {
        IsiXImageGeometry(columns: 512, rows: 512, columnSpacing: spacing, rowSpacing: spacing,
                          imagePosition: IsiXVector3(x: -100, y: -100, z: 0),
                          rowDirection: IsiXVector3(x: 1, y: 0, z: 0), columnDirection: IsiXVector3(x: 0, y: 1, z: 0),
                          sliceThickness: 5, sliceInterval: interval, sliceLocation: 0)
    }

    /// Uma janela coronal do mesmo exame, para o terceiro eixo do hematoma: x do paciente nas colunas, z nas linhas.
    @discardableResult
    func addCoronal(study: String? = "study-1", series: String = "series-cor") -> IsiXViewer {
        let viewer = addViewer(study: study, series: series, description: "CORONAL")
        viewer.stubGeometry = Self.coronalGeometry
        return viewer
    }

    /// Uma janela sagital: y do paciente nas colunas (para trás), z nas linhas (para baixo). O pixel (x, y) é (0, x - 100, 200 - y).
    @discardableResult
    func addSagittal(study: String? = "study-1", series: String = "series-sag") -> IsiXViewer {
        let viewer = addViewer(modality: "MR", study: study, series: series, description: "SAG T1")
        viewer.stubGeometry = IsiXImageGeometry(columns: 512, rows: 512, columnSpacing: 1, rowSpacing: 1,
                                                imagePosition: IsiXVector3(x: 0, y: -100, z: 200), rowDirection: IsiXVector3(x: 0, y: 1, z: 0),
                                                columnDirection: IsiXVector3(x: 0, y: 0, z: -1), sliceThickness: 5, sliceInterval: 5, sliceLocation: 0)
        return viewer
    }

    /// Uma área com esta média (a imitação do kit não conta os pixels: devolve o que se diz aqui).
    func addArea(_ viewer: IsiXViewer, _ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double, mean: Double, deviation: Double = 8,
                 kind: IsiXROIKind = .oval, slice: Int = 20, selected: Bool = false) {
        let count = viewer.stubROIs.filter { $0.name.hasPrefix("Oval") }.count
        let roi = mark(viewer.stubGeometry, kind, "Oval \(count + 1)", [(x0, y0), (x1, y1)], slice: slice, selected: selected)
        viewer.stubROIs.append(roi)
        viewer.stubStatistics[roi.id] = IsiXROIStatistics(stubMean: mean, deviation: deviation, area: 120)
    }

    static let coronalGeometry = IsiXImageGeometry(columns: 512, rows: 512, columnSpacing: 1, rowSpacing: 1,
                                                   imagePosition: IsiXVector3(x: -100, y: 0, z: 100),
                                                   rowDirection: IsiXVector3(x: 1, y: 0, z: 0),
                                                   columnDirection: IsiXVector3(x: 0, y: 0, z: -1),
                                                   sliceThickness: 5, sliceInterval: 5, sliceLocation: 0)

    @discardableResult
    func addViewer(modality: String = "CT", study: String? = "study-1", series: String = "series-1",
                           description: String = "CRANIO", spacing: Double = 1, interval: Double = 5) -> IsiXViewer {
        let viewer = IsiXViewer(stubSeries: IsiXSeriesSummary(stubSliceCount: 40, currentSlice: 20, studyInstanceUID: study,
                                                              seriesInstanceUID: series, seriesDescription: description,
                                                              modality: modality),
                                geometry: geometry(spacing: spacing, interval: interval))
        context.stubViewers.append(viewer)
        return viewer
    }

    /// Linha em pixels; as coordenadas do paciente vêm da geometria, como no IsiX.
    @discardableResult
    func addLine(_ viewer: IsiXViewer, _ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double, slice: Int = 20,
                         selected: Bool = false, withPatientPoints: Bool = true) -> IsiXROI {
        let points = [IsiXPixelPoint(x: x0, y: y0), IsiXPixelPoint(x: x1, y: y1)]
        let roi = IsiXROI(stubKind: .line, name: "Length", slice: slice, points: points,
                          patientPoints: withPatientPoints ? points.map(viewer.stubGeometry.patientPoint(of:)) : [],
                          isSelected: selected)
        viewer.stubROIs.append(roi)
        return roi
    }

    /// Uma marca das ferramentas do IsiX, com o nome que ele dá: "Ângulo 1" tem três pontos, com o vértice no meio;
    /// "Ângulo de Cobb 1", quatro, dois de cada linha.
    func mark(_ geometry: IsiXImageGeometry, _ kind: IsiXROIKind, _ name: String, _ points: [(Double, Double)], slice: Int = 20,
              selected: Bool = false) -> IsiXROI {
        let pixels = points.map { IsiXPixelPoint(x: $0.0, y: $0.1) }
        return IsiXROI(stubKind: kind, name: name, slice: slice, points: pixels, patientPoints: pixels.map(geometry.patientPoint(of:)),
                       isSelected: selected)
    }

    @discardableResult
    func addAngle(_ viewer: IsiXViewer, _ points: [(Double, Double)], slice: Int = 20, selected: Bool = false) -> IsiXROI {
        let roi = mark(viewer.stubGeometry, .angle, "Ângulo 1", points, slice: slice, selected: selected)
        viewer.stubROIs.append(roi)
        return roi
    }

    @discardableResult
    func addCobb(_ viewer: IsiXViewer, _ points: [(Double, Double)], slice: Int = 20, selected: Bool = false) -> IsiXROI {
        let roi = mark(viewer.stubGeometry, .other, "Ângulo de Cobb 1", points, slice: slice, selected: selected)
        viewer.stubROIs.append(roi)
        return roi
    }

    func selectAll(_ viewer: IsiXViewer) {
        for index in viewer.stubROIs.indices { viewer.stubROIs[index].isSelected = true }
    }

    func addPoint(_ viewer: IsiXViewer, _ x: Double, _ y: Double, slice: Int = 20) {
        let points = [IsiXPixelPoint(x: x, y: y)]
        viewer.stubROIs.append(IsiXROI(stubKind: .point, name: "Point", slice: slice, points: points,
                                       patientPoints: points.map(viewer.stubGeometry.patientPoint(of:))))
    }

    func loadStudies() {
        let day = 86_400.0
        context.stubDatabase.stubStudies = [
            IsiXStudy(stubUID: "study-1", patientID: "P1", studyDate: Date(timeIntervalSince1970: 100 * day), modalities: ["MR"]),
            IsiXStudy(stubUID: "study-0", patientID: "P1", studyDate: Date(timeIntervalSince1970: 40 * day), modalities: ["MR"]),
            IsiXStudy(stubUID: "other", patientID: "P2", studyDate: Date(timeIntervalSince1970: 90 * day), modalities: ["MR"]),
        ]
        context.stubDatabase.stubSeries = [
            IsiXSeries(stubUID: "s1-loc", studyUID: "study-1", description: "localizer", modality: "MR", imageCount: 3),
            IsiXSeries(stubUID: "s1-t1", studyUID: "study-1", description: "t1_mprage_sag_p2_iso", modality: "MR", imageCount: 176),
            IsiXSeries(stubUID: "s1-flair", studyUID: "study-1", description: "t2_tirm_tra_dark-fluid", modality: "MR", imageCount: 30),
            IsiXSeries(stubUID: "s1-dwi", studyUID: "study-1", description: "ep2d_diff_3scan_trace_p2", modality: "MR", imageCount: 60),
            IsiXSeries(stubUID: "s1-adc", studyUID: "study-1", description: "ep2d_diff_3scan_trace_p2_ADC", modality: "MR", imageCount: 30),
            IsiXSeries(stubUID: "s0-flair", studyUID: "study-0", description: "AX FLAIR", modality: "MR", imageCount: 28),
            IsiXSeries(stubUID: "s0-t1", studyUID: "study-0", description: "SAG T1", modality: "MR", imageCount: 25),
            IsiXSeries(stubUID: "o-flair", studyUID: "other", description: "t2_tirm_tra_dark-fluid", modality: "MR", imageCount: 30),
        ]
    }

    /// Três exames de um paciente (hoje, o do ano passado e um mais antigo) e um de outro paciente.
    func loadPatients(auto: Bool = true) {
        func study(_ uid: String, _ patient: String, _ day: Double, _ name: String = "RM ENCEFALO", _ modality: String = "MR") -> IsiXStudy {
            IsiXStudy(stubUID: uid, patientID: patient, studyDescription: name, studyDate: Date(timeIntervalSince1970: day * 86_400), modalities: [modality])
        }
        context.stubDatabase.stubStudies = [
            study("hoje", "P1", 700), study("antes", "P1", 300), study("antigo", "P1", 100), study("coluna", "P1", 200, "RM COLUNA LOMBAR"),
            study("outro", "P2", 700),
        ]
        func series(_ uid: String, _ study: String, _ name: String, _ number: Int) -> IsiXSeries {
            IsiXSeries(stubUID: uid, studyUID: study, description: name, modality: "MR", number: number, imageCount: 30)
        }
        context.stubDatabase.stubSeries = [("h", "hoje"), ("a", "antes"), ("v", "antigo"), ("o", "outro")].flatMap { code, uid in
            [series(code + "-loc", uid, "localizer", 1), series(code + "-dwi", uid, "ep2d_diff_TRACEW", 2), series(code + "-flair", uid, "Ax T2 FLAIR", 3)]
        } + [series("h-t1", "hoje", "t1_mprage_sag", 4), series("c-t2", "coluna", "t2_tse_sag", 1)]
        settings.set(auto, forKey: AutoOpen.settingsKey)
        desk.onSwap = { [weak self] place, series in
            guard let self, let viewer = self.context.stubViewers.first(where: { $0.stubSeries.seriesInstanceUID == place.series }) else { return false }
            self.replace(viewer, series: series, study: place.study)
            return true
        }
    }
}

/// Os comandos do complemento, executados como o menu do IsiX os executaria,
/// contra a imitação do IsiXPluginKit (LinuxCheck/IsiXPluginKitStub).
final class GlueTests: XCTestCase {
    /// O XCTest chama os testes na thread principal; o kit exige o ator principal.
    private func onMain(_ body: @MainActor (Harness) throws -> Void) throws {
        try MainActor.assumeIsolated { try body(Harness()) }
    }

    // MARK: registro

    func testActivationRegistersEveryCommandOnce() throws {
        try onMain { h in
        let ids = h.context.stubCommands.map(\.command.id)
        XCTAssertEqual(ids.count, 33)
        XCTAssertEqual(Set(ids).count, ids.count)
        for preset in NeuroWindowPresets.ct { XCTAssertTrue(ids.contains(preset.id)) }
        XCTAssertTrue(ids.contains(NeuroLaudoPlugin.Command.evans))
        XCTAssertTrue(ids.contains(NeuroLaudoPlugin.Command.comparePrior))
        // Comandos de imagem ficam desativados sem visualizador.
        let evans = try XCTUnwrap(h.context.stubCommands.first { $0.command.id == NeuroLaudoPlugin.Command.evans })
        XCTAssertEqual(evans.command.requirement, .viewer)
        }
    }

    // MARK: janelas

    func testWindowPresetCommand() throws {
        try onMain { h in
        let viewer = h.addViewer()
        try h.context.stubRun("janela-osso")
        XCTAssertEqual(viewer.stubWindowLevel, IsiXWindowLevel(center: 600, width: 2800))
        try h.context.stubRun("janela-encefalo")
        XCTAssertEqual(viewer.stubWindowLevel, IsiXWindowLevel(center: 40, width: 80))
        }
    }

    func testWindowPresetRefusesMR() throws {
        try onMain { h in
        let viewer = h.addViewer(modality: "MR")
        let before = viewer.stubWindowLevel
        XCTAssertTrue(try h.problem("janela-osso").contains("tomografia"))
        XCTAssertEqual(viewer.stubWindowLevel, before)
        }
    }

    func testControlOptionDigitAppliesPreset() throws {
        try onMain { h in
        let viewer = h.addViewer()
        let handler = try XCTUnwrap(h.context.stubInputHandlers.first).handler
        func key(_ code: UInt16, _ flags: NSEvent.ModifierFlags) -> IsiXViewerInput {
            IsiXViewerInput(kind: .keyDown, viewerID: viewer.id, position: IsiXSlicePosition(slice: 20, phase: 0),
                            location: IsiXPixelPoint(x: 0, y: 0), modifierFlags: flags, keyCode: code)
        }
        XCTAssertTrue(handler(key(21, [.control, .option])))            // tecla 4 = Osso
        XCTAssertEqual(viewer.stubWindowLevel, IsiXWindowLevel(center: 600, width: 2800))
        XCTAssertTrue(h.presenter.shown.isEmpty, "a janela muda na própria imagem: não precisa de aviso")
        XCTAssertFalse(handler(key(21, [.control, .option, .command])))
        XCTAssertFalse(handler(key(0, [.control, .option])))            // tecla que não é número
        XCTAssertEqual(viewer.stubWindowLevel, IsiXWindowLevel(center: 600, width: 2800))
        }
    }

    // MARK: Evans

    func testEvansCommand() throws {
        try onMain { h in
        let viewer = h.addViewer()
        let skull = h.addLine(viewer, 40, 200, 160, 200)   // 120 mm
        let horns = h.addLine(viewer, 80, 180, 122, 180)   // 42 mm
        h.addLine(viewer, 0, 0, 300, 0, slice: 5)          // outro corte: ignorada
        try h.context.stubRun(NeuroLaudoPlugin.Command.evans)
        let outcome = try XCTUnwrap(h.presenter.shown.last)
        XCTAssertEqual(outcome.title, "Índice de Evans")
        XCTAssertTrue(outcome.text.contains("0,35"), outcome.text)
        XCTAssertTrue(outcome.text.contains("ventriculomegalia"), outcome.text)
        XCTAssertEqual(viewer.stubROIs.first { $0.id == horns.id }?.name, "Cornos frontais")
        XCTAssertEqual(viewer.stubROIs.first { $0.id == skull.id }?.name, "Crânio (interno)")
        }
    }

    func testEvansNeedsExactlyTwoLinesOrTwoSelected() throws {
        try onMain { h in
        let viewer = h.addViewer()
        h.addLine(viewer, 40, 200, 160, 200)
        XCTAssertEqual(try h.problem(NeuroLaudoPlugin.Command.evans), MeasureError.needsTwoLines(found: 1).localizedDescription)
        h.addLine(viewer, 80, 180, 116, 180)
        h.addLine(viewer, 0, 0, 10, 0)
        XCTAssertEqual(try h.problem(NeuroLaudoPlugin.Command.evans), MeasureError.needsTwoLines(found: 3).localizedDescription)
        // Com duas selecionadas entre três, valem as selecionadas.
        viewer.stubROIs[0].isSelected = true
        viewer.stubROIs[1].isSelected = true
        try h.context.stubRun(NeuroLaudoPlugin.Command.evans)
        XCTAssertTrue(try XCTUnwrap(h.presenter.shown.last).text.contains("0,30"))
        }
    }

    func testLengthsUsePixelSpacingWhenPatientPointsAreMissing() throws {
        try onMain { h in
        let viewer = h.addViewer(spacing: 0.5)
        h.addLine(viewer, 0, 100, 240, 100, withPatientPoints: false)   // 240 px × 0,5 = 120 mm
        h.addLine(viewer, 0, 80, 84, 80, withPatientPoints: false)      // 84 px × 0,5 = 42 mm
        try h.context.stubRun(NeuroLaudoPlugin.Command.evans)
        let text = try XCTUnwrap(h.presenter.shown.last).text
        XCTAssertTrue(text.contains("42,0 mm") && text.contains("120,0 mm"), text)
        }
    }

    // MARK: linha média

    func testMidlineShiftWithLineAndPoint() throws {
        try onMain { h in
        let viewer = h.addViewer()
        h.addLine(viewer, 100, 20, 100, 190)      // linha média em x = 100 px → x = 0 mm
        h.addPoint(viewer, 106.2, 100)            // septo 6,2 mm para +x (esquerda do paciente)
        try h.context.stubRun(NeuroLaudoPlugin.Command.midline)
        XCTAssertEqual(try XCTUnwrap(h.presenter.shown.last).text, "Desvio das estruturas da linha média de 6,2 mm para a esquerda.")
        XCTAssertTrue(viewer.stubROIs.contains { $0.name == "Linha média" })
        XCTAssertTrue(viewer.stubROIs.contains { $0.name == "Septo pelúcido" })
        }
    }

    func testMidlineShiftWithTwoLines() throws {
        try onMain { h in
        let viewer = h.addViewer()
        h.addLine(viewer, 100, 20, 100, 190)
        h.addLine(viewer, 100, 100, 95, 100)      // da linha média até o septo, 5 mm para −x (direita)
        try h.context.stubRun(NeuroLaudoPlugin.Command.midline)
        XCTAssertEqual(try XCTUnwrap(h.presenter.shown.last).text, "Desvio das estruturas da linha média de 5,0 mm para a direita.")
        }
    }

    func testMidlineShiftNeedsBoth() throws {
        try onMain { h in
        let viewer = h.addViewer()
        h.addLine(viewer, 100, 20, 100, 190)
        XCTAssertEqual(try h.problem(NeuroLaudoPlugin.Command.midline), MeasureError.needsLineAndPoint.localizedDescription)
        }
    }

    // MARK: Hematoma

    private let hematomaText = "Hematoma medindo 4,0 x 3,0 x 2,0 cm, com volume estimado de 12,5 mL (A x B x C x 0,52)."

    /// Dois eixos no axial (40 e 30 mm) e o terceiro (20 mm) no coronal.
    @MainActor private func drawHematoma(_ h: Harness, axial: IsiXViewer, coronal: IsiXViewer) {
        h.addLine(axial, 120, 85, 120, 115)
        h.addLine(axial, 100, 100, 140, 100)
        h.addLine(coronal, 120, 90, 120, 110)
    }

    func testHematomaJoinsTheLinesOfTwoWindowsWhicheverIsInFront() throws {
        try onMain { h in
        let axial = h.addViewer()
        let coronal = h.addCoronal()
        drawHematoma(h, axial: axial, coronal: coronal)
        for front in [axial, coronal] {
            try h.context.stubRun(NeuroLaudoPlugin.Command.hematoma, viewer: front)
            XCTAssertEqual(h.presenter.shown.last?.text, hematomaText)
        }
        XCTAssertEqual(Set(axial.stubROIs.map(\.name)), ["Hematoma A", "Hematoma B"])
        XCTAssertEqual(coronal.stubROIs.map(\.name), ["Hematoma C"])
        }
    }

    /// O eixo do outro plano é o último da frase mesmo quando é o maior dos três.
    func testHematomaThirdAxisIsTheOneFromTheOtherWindow() throws {
        try onMain { h in
        let axial = h.addViewer()
        let coronal = h.addCoronal()
        h.addLine(axial, 120, 85, 120, 115)
        h.addLine(axial, 100, 100, 140, 100)
        h.addLine(coronal, 120, 90, 120, 140)
        try h.context.stubRun(NeuroLaudoPlugin.Command.hematoma)
        XCTAssertTrue(try XCTUnwrap(h.presenter.shown.last).text.hasPrefix("Hematoma medindo 4,0 x 3,0 x 5,0 cm"))
        }
    }

    func testHematomaIgnoresWindowsOfOtherStudies() throws {
        try onMain { h in
        let axial = h.addViewer()
        let coronal = h.addCoronal()
        let other = h.addViewer(study: "study-2", series: "series-2")
        h.addLine(other, 10, 10, 60, 10)
        drawHematoma(h, axial: axial, coronal: coronal)
        try h.context.stubRun(NeuroLaudoPlugin.Command.hematoma, viewer: axial)
        XCTAssertEqual(h.presenter.shown.last?.text, hematomaText)
        XCTAssertEqual(other.stubROIs.map(\.name), ["Length"])
        }
    }

    /// A mesma série aberta em duas janelas mostra as mesmas linhas: contam uma vez.
    func testHematomaCountsTheSameSeriesInTwoWindowsOnce() throws {
        try onMain { h in
        let axial = h.addViewer()
        let copy = h.addViewer()
        let coronal = h.addCoronal()
        drawHematoma(h, axial: axial, coronal: coronal)
        copy.stubROIs = axial.stubROIs
        try h.context.stubRun(NeuroLaudoPlugin.Command.hematoma)
        XCTAssertEqual(h.presenter.shown.last?.text, hematomaText)
        }
    }

    func testHematomaUsesTheThreeSelectedLinesWhenThereAreMore() throws {
        try onMain { h in
        let axial = h.addViewer()
        let coronal = h.addCoronal()
        h.addLine(axial, 10, 10, 200, 10)                      // outra medida, não selecionada
        h.addLine(axial, 100, 100, 140, 100, selected: true)
        h.addLine(axial, 120, 85, 120, 115, selected: true)
        h.addLine(coronal, 120, 90, 120, 110, selected: true)
        try h.context.stubRun(NeuroLaudoPlugin.Command.hematoma)
        XCTAssertEqual(h.presenter.shown.last?.text, hematomaText)
        }
    }

    /// Janela dividida em quadros: o IsiX só informa o corte do quadro selecionado, e a terceira linha está em outro.
    func testHematomaFindsALineOnASliceThatIsNotTheCurrentOne() throws {
        try onMain { h in
        let axial = h.addViewer()
        h.addLine(axial, 100, 100, 140, 100)
        h.addLine(axial, 120, 85, 120, 115)
        h.addLine(axial, 100, 100, 150, 100, slice: 25)
        for current in [20, 25] {
            axial.stubSeries.currentSlice = current
            try h.context.stubRun(NeuroLaudoPlugin.Command.hematoma)
            let text = try XCTUnwrap(h.presenter.shown.last).text
            XCTAssertTrue(text.hasPrefix("Hematoma medindo 4,0 x 3,0 x 5,0 cm"), text)
            XCTAssertTrue(text.contains("Atenção"), text)      // o terceiro eixo está no mesmo plano
        }
        }
    }

    /// Uma linha de um plano do MPR, com a geometria de `like`.
    @MainActor private func mprLine(_ like: IsiXViewer, _ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double,
                                    plane: Int) -> IsiXROI {
        let points = [IsiXPixelPoint(x: x0, y: y0), IsiXPixelPoint(x: x1, y: y1)]
        return IsiXROI(stubKind: .line, name: "Length", slice: plane, points: points,
                       patientPoints: points.map(like.stubGeometry.patientPoint(of:)))
    }

    /// Um MPR aberto a partir de `source`: o plano 0 é o axial e o 1, o coronal.
    @MainActor private func openMPR(_ h: Harness, source: IsiXViewer, axial: [IsiXROI], coronal: [IsiXROI],
                                    like coronalViewer: IsiXViewer, coronalShown: Bool = true) {
        h.context.stubMPRWindows = [IsiXMPRWindow(stubSnapshot: IsiXMPRSnapshot(stubSource: source.id, planes: [
            IsiXMPRPlane(stubIndex: 0, geometry: source.stubGeometry, measurements: axial),
            IsiXMPRPlane(stubIndex: 1, geometry: coronalViewer.stubGeometry, isInteractive: coronalShown, measurements: coronal),
        ]))]
    }

    func testHematomaReadsTheThreeLinesOfAnMPRWindow() throws {
        try onMain { h in
        let coronal = h.addCoronal()
        h.context.stubViewers = []
        let axial = h.addViewer()
        openMPR(h, source: axial, axial: [mprLine(axial, 120, 85, 120, 115, plane: 0), mprLine(axial, 100, 100, 140, 100, plane: 0)],
                coronal: [mprLine(coronal, 120, 90, 120, 110, plane: 1)], like: coronal)
        try h.context.stubRun(NeuroLaudoPlugin.Command.hematoma)
        XCTAssertEqual(h.presenter.shown.last?.text, hematomaText)
        }
    }

    /// G no MPR toma as três linhas por uma lesão; N H diz que é hematoma, e a frase da lesão sai do texto.
    func testHematomaAfterGOnTheMPRReplacesTheLesion() throws {
        try onMain { h in
        let coronal = h.addCoronal()
        h.context.stubViewers = []
        let axial = h.addViewer()
        openMPR(h, source: axial, axial: [mprLine(axial, 120, 85, 120, 115, plane: 0), mprLine(axial, 100, 100, 140, 100, plane: 0)],
                coronal: [mprLine(coronal, 120, 90, 120, 110, plane: 1)], like: coronal)
        h.desk.isReconstructionInFront = true
        try h.context.stubRun(NeuroLaudoPlugin.Command.measure)
        XCTAssertEqual(h.presenter.copied.last, "4,0 x 3,0 x 2,0 cm")
        XCTAssertEqual(h.plugin.reports.book(for: "study-1")?.ordered.map(\.kind), [.lesion])
        try h.context.stubRun(NeuroLaudoPlugin.Command.hematoma)
        XCTAssertEqual(h.plugin.reports.book(for: "study-1")?.ordered.map(\.kind), [.hematoma])
        }
    }

    /// Dois eixos na série e o terceiro no MPR, que também repete uma das linhas da série: ela conta uma vez.
    func testHematomaJoinsTheSeriesAndTheMPR() throws {
        try onMain { h in
        let coronal = h.addCoronal()
        h.context.stubViewers = []
        let axial = h.addViewer()
        let repeated = h.addLine(axial, 100, 100, 140, 100)
        h.addLine(axial, 120, 85, 120, 115)
        openMPR(h, source: axial, axial: [repeated], coronal: [mprLine(coronal, 120, 90, 120, 110, plane: 1)], like: coronal)
        try h.context.stubRun(NeuroLaudoPlugin.Command.hematoma)
        XCTAssertEqual(h.presenter.shown.last?.text, hematomaText)
        XCTAssertEqual(axial.stubROIs.map(\.name), ["Hematoma A", "Hematoma B"])
        }
    }

    /// O MPR de outro exame e um plano que não está à mostra não contam.
    func testHematomaIgnoresTheMPROfAnotherStudyAndHiddenPlanes() throws {
        try onMain { h in
        let coronal = h.addCoronal()
        h.context.stubViewers = []
        let axial = h.addViewer()
        h.addLine(axial, 100, 100, 140, 100)
        h.addLine(axial, 120, 85, 120, 115)
        let third = [mprLine(coronal, 120, 90, 120, 110, plane: 1)]
        openMPR(h, source: axial, axial: [], coronal: third, like: coronal, coronalShown: false)
        XCTAssertEqual(try h.problem(NeuroLaudoPlugin.Command.hematoma, viewer: axial),
                       MeasureError.needsThreeLines(found: 2, windows: ["«CRANIO»: 2", "janela de reconstrução (MPR): 0"]).localizedDescription)
        let other = h.addViewer(study: "study-2", series: "series-2")
        openMPR(h, source: other, axial: [], coronal: third, like: coronal)
        XCTAssertEqual(try h.problem(NeuroLaudoPlugin.Command.hematoma, viewer: axial),
                       MeasureError.needsThreeLines(found: 2, windows: ["«CRANIO»: 2"]).localizedDescription)
        }
    }

    /// As linhas do Evans ou de outro corte não atrapalham as três que estão na tela.
    func testHematomaIgnoresOlderMeasuresOnOtherSlices() throws {
        try onMain { h in
        let axial = h.addViewer()
        let coronal = h.addCoronal()
        h.addLine(axial, 40, 200, 160, 200)
        h.addLine(axial, 80, 180, 122, 180)
        try h.context.stubRun(NeuroLaudoPlugin.Command.evans, viewer: axial)
        h.addLine(axial, 10, 10, 90, 10, slice: 5)
        drawHematoma(h, axial: axial, coronal: coronal)
        try h.context.stubRun(NeuroLaudoPlugin.Command.hematoma)
        XCTAssertEqual(h.presenter.shown.last?.text, hematomaText)
        }
    }

    func testHematomaExplainsWhatIsMissing() throws {
        try onMain { h in
        let axial = h.addViewer()
        h.addLine(axial, 100, 100, 140, 100)
        h.addLine(axial, 120, 85, 120, 115)
        XCTAssertTrue(try h.problem(NeuroLaudoPlugin.Command.hematoma).contains("«CRANIO»: 2"))
        XCTAssertEqual(axial.stubROIs.map(\.name), ["Length", "Length"])   // sem medida, nada é rotulado
        }
    }

    // MARK: ASPECTS

    func testAspectsOpensPanel() throws {
        try onMain { h in
        try h.context.stubRun(NeuroLaudoPlugin.Command.aspects)
        XCTAssertEqual(h.presenter.aspectsRequests, 1)
        }
    }

    // MARK: protocolo e comparação


    func testProtocolOpensSeriesInOrderAndReportsMissing() throws {
        try onMain { h in
        h.loadStudies()
        h.context.stubDatabase.stubSelection = IsiXDatabaseSelection(stubStudies: [h.context.stubDatabase.stubStudies[0]])
        try h.context.stubRun(NeuroLaudoPlugin.Command.protocolAuto)
        XCTAssertEqual(h.context.stubDatabase.stubOpened, ["s1-flair", "s1-dwi", "s1-adc", "s1-t1"])
        let outcome = try XCTUnwrap(h.presenter.shown.last)
        XCTAssertTrue(outcome.text.contains("Não encontrei: SWI ou T2*, T2."), outcome.text)
        }
    }

    func testProtocolSkipsSeriesAlreadyOpen() throws {
        try onMain { h in
        h.loadStudies()
        h.addViewer(modality: "MR", study: "study-1", series: "s1-flair", description: "t2_tirm_tra_dark-fluid")
        try h.context.stubRun(NeuroLaudoPlugin.Command.protocolAuto)
        XCTAssertEqual(h.context.stubDatabase.stubOpened, ["s1-dwi", "s1-adc", "s1-t1"])
        }
    }

    func testProtocolWithoutStudyExplainsWhatToDo() throws {
        try onMain { h in
        XCTAssertTrue(try h.problem(NeuroLaudoPlugin.Command.protocolAuto).contains("Selecione um exame"))
        }
    }

    func testCompareWithPriorOpensCounterpart() throws {
        try onMain { h in
        h.loadStudies()
        h.addViewer(modality: "MR", study: "study-1", series: "s1-flair", description: "t2_tirm_tra_dark-fluid")
        try h.context.stubRun(NeuroLaudoPlugin.Command.comparePrior)
        // Abre a FLAIR do exame anterior do mesmo paciente, não a de outro paciente.
        XCTAssertEqual(h.context.stubDatabase.stubOpened, ["s0-flair"])
        }
    }

    func testCompareWithPriorWithoutPriorExplains() throws {
        try onMain { h in
        h.loadStudies()
        h.addViewer(modality: "MR", study: "other", series: "o-flair", description: "t2_tirm_tra_dark-fluid")
        XCTAssertTrue(try h.problem(NeuroLaudoPlugin.Command.comparePrior).contains("Não há exame anterior"))
        XCTAssertTrue(h.context.stubDatabase.stubOpened.isEmpty)
        }
    }

    // MARK: fim

    func testDeactivateReleasesEverything() throws {
        try onMain { h in
        h.plugin.deactivate()
        XCTAssertNil(h.plugin.presenter)
        }
    }
}
