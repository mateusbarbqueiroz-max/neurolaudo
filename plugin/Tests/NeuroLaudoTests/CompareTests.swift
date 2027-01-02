import XCTest
import IsiXPluginKit
@testable import NeuroLaudo

/// U: o exame anterior ao lado, no mesmo nível, e a volta às janelas de antes.
final class CompareTests: XCTestCase {
    private func onMain(_ body: @MainActor (Harness) throws -> Void) throws {
        try MainActor.assumeIsolated { try body(try Harness()) }
    }

    /// Um exame de RM de hoje com DWI, FLAIR e T1, e o do ano passado com DWI e FLAIR.
    @MainActor private func load(_ h: Harness) {
        let day = 86_400.0
        h.context.stubDatabase.stubStudies = [
            IsiXStudy(stubUID: "hoje", patientID: "P1", studyDescription: "RM ENCEFALO", studyDate: Date(timeIntervalSince1970: 700 * day), modalities: ["MR"]),
            IsiXStudy(stubUID: "antes", patientID: "P1", studyDescription: "RM ENCEFALO", studyDate: Date(timeIntervalSince1970: 300 * day), modalities: ["MR"]),
            IsiXStudy(stubUID: "outro", patientID: "P2", studyDescription: "RM ENCEFALO", studyDate: Date(timeIntervalSince1970: 700 * day), modalities: ["MR"]),
        ]
        func series(_ uid: String, _ study: String, _ name: String, _ number: Int) -> IsiXSeries {
            IsiXSeries(stubUID: uid, studyUID: study, description: name, modality: "MR", number: number, imageCount: 30)
        }
        h.context.stubDatabase.stubSeries = [
            series("h-loc", "hoje", "localizer", 1), series("h-dwi", "hoje", "ep2d_diff_TRACEW", 2), series("h-flair", "hoje", "t2_tirm_tra_dark-fluid", 3),
            series("h-t1", "hoje", "t1_mprage_sag", 4),
            series("a-loc", "antes", "localizer", 1), series("a-dwi", "antes", "Ax DWI b1000", 2), series("a-flair", "antes", "Ax T2 FLAIR", 3),
            series("o-dwi", "outro", "Ax DWI b1000", 2),
        ]
        h.settings.set(false, forKey: AutoOpen.settingsKey)
        h.desk.onSwap = { [weak h] place, series in
            guard let h, let viewer = h.context.stubViewers.first(where: { $0.stubSeries.seriesInstanceUID == place.series }) else { return false }
            h.replace(viewer, series: series, study: place.study)
            return true
        }
    }

    @MainActor private func openToday(_ h: Harness) throws -> IsiXViewer {
        load(h)
        return try XCTUnwrap(try h.context.stubDatabase.openViewer(forSeries: "h-dwi"))
    }

    @MainActor private func onScreen(_ h: Harness) -> [String] { h.context.stubViewers.compactMap(\.stubSeries.seriesInstanceUID) }

    /// As linhas desenhadas ficam em uma série do exame ("OsiriX ROI SR"), que não é imagem para comparar.
    func testMarksSeriesIsNotCompared() throws {
        try onMain { h in
            h.loadStudies()
            for study in ["study-1", "study-0"] {
                h.context.stubDatabase.stubSeries.append(IsiXSeries(stubUID: study + "-marcas", studyUID: study, description: "OsiriX ROI SR",
                                                                    modality: "SR", number: 5002, imageCount: 2))
            }
            let plans = try CompareCommand.plans(current: "study-1", prior: "study-0", database: h.context.database())
            XCTAssertFalse(plans.isEmpty)
            XCTAssertFalse(plans.contains { $0.current.series == "study-1-marcas" })
        }
    }

    func testComparePutsTheSameSequenceBesideAndSaysHowToGoOn() throws {
        try onMain { h in
        let viewer = try openToday(h)
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        XCTAssertEqual(onScreen(h), ["h-dwi", "a-dwi"])
        XCTAssertEqual(h.desk.requests, [.keep, .pair(SeriesPlace(study: "hoje", series: "h-dwi"), SeriesPlace(study: "antes", series: "a-dwi"))])
        // O painel abre com o par à mostra: o par continua lado a lado, na área que sobrou.
        h.desk.requests = []
        h.presenter.panelFrame = CGRect(x: 1588, y: 500, width: 316, height: 500)
        h.plugin.togglePanel()
        XCTAssertEqual(h.desk.requests, [.pair(SeriesPlace(study: "hoje", series: "h-dwi"), SeriesPlace(study: "antes", series: "a-dwi"))])
        XCTAssertNotNil(h.desk.seriesKeys, "⌘→ e ⌘← são do par enquanto ele está na tela")
        }
    }

    func testCompareAgainClosesThePriorItOpenedAndRestoresTheWindows() throws {
        try onMain { h in
        let viewer = try openToday(h)
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        h.desk.requests = []
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        XCTAssertEqual(h.desk.requests, [.close(["antes"]), .restore])
        XCTAssertEqual(onScreen(h), ["h-dwi"])
        XCTAssertNil(h.desk.seriesKeys, "sem par, ⌘→ volta a ser do IsiX")
        XCTAssertNil(h.plugin.pairShown)
        }
    }

    /// A janela que fecha passa a vez à que está atrás dela, que com dois monitores é outra série: quem diz qual fica ativa é o complemento.
    func testEndingThePairLeavesTheReadingWindowActive() throws {
        try onMain { h in
        let viewer = try openToday(h)
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        // U com a janela do exame anterior ativa, que fecha: a vez é da série que se comparava, também se ⌘→ a trocou.
        let keys = try XCTUnwrap(h.desk.seriesKeys)
        keys(1)
        let right = try XCTUnwrap(h.plugin.pairShown?.priorViewer), prior = try h.context.viewer(withID: right)
        XCTAssertTrue(h.context.stubPress("u", viewer: prior))
        XCTAssertEqual(h.desk.focus, SeriesPlace(study: "hoje", series: "h-flair"))
        }
    }

    func testEndingThePairFromItsOwnWindowKeepsItActive() throws {
        try onMain { h in
        let viewer = try openToday(h)
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        XCTAssertEqual(h.desk.focus, SeriesPlace(study: "hoje", series: "h-dwi"))
        }
    }

    /// Trinta cortes axiais, de 5 em 5 mm.
    @MainActor private func stack(_ viewer: IsiXViewer) throws {
        let pixels = IsiXPixelData.float32(try IsiXPixelBuffer(width: 2, height: 2, samples: [Float](repeating: 0, count: 4)))
        viewer.stubSlices = (0..<30).map { slice in
            (IsiXImageGeometry(columns: 2, rows: 2, columnSpacing: 1, rowSpacing: 1, imagePosition: IsiXVector3(x: 0, y: 0, z: 5 * Double(slice)),
                               rowDirection: IsiXVector3(x: 1, y: 0, z: 0), columnDirection: IsiXVector3(x: 0, y: 1, z: 0), sliceThickness: 4,
                               sliceInterval: 5, sliceLocation: 5 * Double(slice)), pixels)
        }
    }

    /// No MPR, o que se lê é o ponto da cruz: a comparação parte da série de onde ele veio, no corte que passa por ali.
    func testFromTheMPRTheComparisonStartsAtTheCross() throws {
        try onMain { h in
        let viewer = try openToday(h)
        let source = try XCTUnwrap(try h.context.stubDatabase.openViewer(forSeries: "h-flair"))
        try stack(source)
        try source.setCurrentSlice(3)
        let scene = IsiXMPRSnapshot(stubSource: source.id, planes: [], cross: IsiXVector3(x: 30, y: 40, z: 111))
        h.context.stubMPRWindows = [IsiXMPRWindow(stubSnapshot: scene)]
        // Atrás das séries, ele não conta.
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        XCTAssertEqual(h.desk.requests.last, .pair(SeriesPlace(study: "hoje", series: "h-dwi"), SeriesPlace(study: "antes", series: "a-dwi")))
        XCTAssertEqual(try source.currentPosition().slice, 3)
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        h.advance(5)
        h.desk.isReconstructionInFront = true
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        XCTAssertEqual(h.desk.requests.last, .pair(SeriesPlace(study: "hoje", series: "h-flair"), SeriesPlace(study: "antes", series: "a-flair")))
        XCTAssertEqual(try source.currentPosition().slice, 22)
        }
    }

    /// O MPR que ficou aberto de outro exame não diz nada sobre este.
    func testTheMPRofAnotherExamDoesNotCount() throws {
        try onMain { h in
        let viewer = try openToday(h)
        let other = try XCTUnwrap(try h.context.stubDatabase.openViewer(forSeries: "o-dwi"))
        for window in [viewer, other] { try stack(window) }
        let scene = IsiXMPRSnapshot(stubSource: other.id, planes: [], cross: IsiXVector3(x: 30, y: 40, z: 111))
        h.context.stubMPRWindows = [IsiXMPRWindow(stubSnapshot: scene)]
        h.desk.isReconstructionInFront = true
        let before = try viewer.currentPosition().slice
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        XCTAssertEqual(h.desk.requests.last, .pair(SeriesPlace(study: "hoje", series: "h-dwi"), SeriesPlace(study: "antes", series: "a-dwi")))
        XCTAssertEqual(try viewer.currentPosition().slice, before)
        }
    }

    func testPriorAlreadyOnScreenStaysOpenWhenThePairEnds() throws {
        try onMain { h in
        let viewer = try openToday(h)
        _ = try h.context.stubDatabase.openViewer(forSeries: "a-flair")
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        h.desk.requests = []
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        XCTAssertEqual(h.desk.requests, [.restore], "o usuário já tinha aberto o exame anterior: fica")
        }
    }

    func testAPriorThatStaysOpenMayStayActive() throws {
        try onMain { h in
        let viewer = try openToday(h)
        let prior = try h.context.stubDatabase.openViewer(forSeries: "a-dwi")
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        XCTAssertTrue(h.context.stubPress("u", viewer: prior))
        XCTAssertEqual(h.desk.focus, SeriesPlace(study: "antes", series: "a-dwi"))
        }
    }

    func testCommandArrowStepsBothExamsThroughTheSharedSeries() throws {
        try onMain { h in
        let viewer = try openToday(h)
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        let keys = try XCTUnwrap(h.desk.seriesKeys)
        keys(1)
        XCTAssertEqual(onScreen(h), ["h-flair", "a-flair"], "o T1 não existe no anterior e o localizador não conta")
        keys(1)
        XCTAssertEqual(onScreen(h), ["h-dwi", "a-dwi"], "depois da última, volta à primeira")
        keys(-1)
        XCTAssertEqual(onScreen(h), ["h-flair", "a-flair"])
        XCTAssertNotNil(h.plugin.pairShown)
        }
    }

    func testThumbnailOnTheLeftBringsTheEquivalentOfThePrior() throws {
        try onMain { h in
        let viewer = try openToday(h)
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        h.replace(viewer, series: "h-flair", study: "hoje")
        XCTAssertEqual(onScreen(h), ["h-flair", "a-flair"])
        // O T1 não tem equivalente: a direita fica como está e o aviso diz isso.
        h.replace(viewer, series: "h-t1", study: "hoje")
        XCTAssertEqual(onScreen(h), ["h-t1", "a-flair"])
        XCTAssertEqual(h.presenter.shown.last?.style, .problem)
        XCTAssertTrue(try XCTUnwrap(h.presenter.shown.last?.text).contains("À direita continua a série de antes"))
        }
    }

    /// O exame anterior não tem a série que se lê, nem parecida: vem a primeira que os dois têm, e o aviso diz isso.
    @MainActor func lackingSeriesBringsTheFirstPair() async throws {
        let h = try Harness()
        load(h)
        _ = try h.context.stubDatabase.openViewer(forSeries: "h-flair")
        let viewer = try XCTUnwrap(try h.context.stubDatabase.openViewer(forSeries: "h-t1"))
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        XCTAssertEqual(h.desk.requests, [.keep, .pair(SeriesPlace(study: "hoje", series: "h-flair"), SeriesPlace(study: "antes", series: "a-flair"))])
        XCTAssertEqual(onScreen(h), ["h-flair", "h-t1", "a-flair"], "a série que se lia continua aberta")
        await h.plugin.levelTask?.value
        let notice = try XCTUnwrap(h.presenter.shown.last)
        XCTAssertEqual(notice.style, .notice)
        XCTAssertTrue(notice.text.hasPrefix("O exame anterior não tem equivalente a «t1_mprage_sag». Comparando «t2_tirm_tra_dark-fluid» com «Ax T2 FLAIR» de "), notice.text)
    }
    func testASeriesThePriorLacksStillBringsThePrior() async throws { try await lackingSeriesBringsTheFirstPair() }

    /// Sem T1 com contraste no anterior, vale o T1 sem contraste do mesmo plano: a série que se lê continua à esquerda.
    @MainActor func lackingSeriesIsPutBesideTheClosest() async throws {
        let h = try Harness()
        load(h)
        func series(_ uid: String, _ study: String, _ name: String, _ number: Int) -> IsiXSeries {
            IsiXSeries(stubUID: uid, studyUID: study, description: name, modality: "MR", number: number, imageCount: 30)
        }
        h.context.stubDatabase.stubSeries += [series("h-gd", "hoje", "t1_mprage_sag_GD", 5), series("h-swi", "hoje", "SWI_Images_tra", 6),
                                              series("a-t1", "antes", "Sag T1", 4), series("a-gre", "antes", "Ax T2* GRE", 5)]
        let viewer = try XCTUnwrap(try h.context.stubDatabase.openViewer(forSeries: "h-gd"))
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        XCTAssertEqual(onScreen(h), ["h-gd", "a-t1"])
        await h.plugin.levelTask?.value
        XCTAssertTrue(try XCTUnwrap(h.presenter.shown.last?.text).hasPrefix("O exame anterior não tem equivalente a «t1_mprage_sag_GD». Comparando com «Sag T1» (ao que consta, sem contraste) de "),
                      h.presenter.shown.last?.text ?? "")
        // Com o par na tela, a miniatura também traz a parecida.
        h.replace(viewer, series: "h-swi", study: "hoje")
        XCTAssertEqual(onScreen(h), ["h-swi", "a-gre"])
        // Com equivalente, nada de especial a dizer.
        h.replace(viewer, series: "h-flair", study: "hoje")
        XCTAssertEqual(onScreen(h), ["h-flair", "a-flair"])
        await h.plugin.levelTask?.value
        XCTAssertTrue(try XCTUnwrap(h.presenter.shown.last?.text).hasPrefix("«Ax T2 FLAIR» de "), h.presenter.shown.last?.text ?? "")
    }
    func testASeriesThePriorLacksIsPutBesideTheClosestOne() async throws { try await lackingSeriesIsPutBesideTheClosest() }

    /// Enquanto o anterior ainda chega, a série que falta pode estar por vir: nada de outro par no lugar.
    func testWhileThePriorArrivesAMissingSeriesIsWaitedFor() throws {
        try onMain { h in
        load(h)
        h.context.stubEmit(h.arrival([("antes", "a-dwi")], complete: false), kind: .imagesAdded)
        h.context.stubDatabase.stubSeries.removeAll { $0.seriesInstanceUID == "a-flair" }
        let viewer = try XCTUnwrap(try h.context.stubDatabase.openViewer(forSeries: "h-flair"))
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        XCTAssertEqual(onScreen(h), ["h-flair"])
        XCTAssertTrue(try XCTUnwrap(h.presenter.shown.last?.text).contains("ainda está chegando do PACS"), h.presenter.shown.last?.text ?? "")
        }
    }

    func testThumbnailOnTheRightIsKept() throws {
        try onMain { h in
        let viewer = try openToday(h)
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        let prior = try XCTUnwrap(h.context.stubViewers.last)
        h.replace(prior, series: "a-flair", study: "antes")
        XCTAssertEqual(onScreen(h), ["h-dwi", "a-flair"], "o usuário escolheu comparar com outra série")
        XCTAssertEqual(h.plugin.pairShown?.prior.series, "a-flair")
        }
    }

    func testOpeningAnythingElseEndsThePair() throws {
        try onMain { h in
        let viewer = try openToday(h)
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        _ = try h.context.stubDatabase.openViewer(forSeries: "o-dwi")
        XCTAssertNil(h.plugin.pairShown)
        XCTAssertNil(h.desk.seriesKeys)
        }
    }

    func testClosingOneSideEndsThePair() throws {
        try onMain { h in
        let viewer = try openToday(h)
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        h.context.stubClose(try XCTUnwrap(h.context.stubViewers.last))
        XCTAssertNil(h.plugin.pairShown)
        }
    }

    /// Com o nome da tabela TUSS, cervical e lombar se chamam igual; as séries dizem qual é qual.
    func testLevelsOfTheSpineAreToldApartByTheSeries() throws {
        try onMain { h in
        load(h)
        let database = h.context.stubDatabase
        for index in database.stubStudies.indices { database.stubStudies[index].studyDescription = "RM - Coluna cervical ou dorsal ou lombar" }
        @MainActor func rename(_ names: [String: String]) {
            for index in database.stubSeries.indices {
                if let name = names[database.stubSeries[index].seriesInstanceUID] { database.stubSeries[index].seriesDescription = name }
            }
        }
        rename(["h-dwi": "t2_tse_sag_lombar", "h-flair": "t1_tse_sag_lombar", "h-t1": "t2_tse_tra_lombar",
                "a-dwi": "t2_tse_sag_cervical", "a-flair": "t1_tse_sag_cervical"])
        let viewer = try XCTUnwrap(try database.openViewer(forSeries: "h-dwi"))
        _ = try h.problem(NeuroLaudoPlugin.Command.comparePrior, viewer: viewer)
        XCTAssertEqual(onScreen(h), ["h-dwi"], "a cervical não é o exame anterior da lombar")
        rename(["a-dwi": "t2_tse_sag_lombar", "a-flair": "t1_tse_sag_lombar"])
        try h.context.stubRun(NeuroLaudoPlugin.Command.comparePrior, viewer: viewer)
        XCTAssertEqual(Set(onScreen(h)), ["h-dwi", "a-dwi"])
        h.plugin.techniqueCache = [:]
        try h.context.stubRun(NeuroLaudoPlugin.Command.technique, viewer: viewer)
        XCTAssertTrue(try XCTUnwrap(h.presenter.copied.last).contains("Ressonância magnética da coluna lombar do dia"), h.presenter.copied.last ?? "")
        }
    }

    func testWithoutPriorExamItOnlyWarns() throws {
        try onMain { h in
        load(h)
        let viewer = try XCTUnwrap(try h.context.stubDatabase.openViewer(forSeries: "o-dwi"))
        _ = try h.problem(NeuroLaudoPlugin.Command.comparePrior, viewer: viewer)
        XCTAssertEqual(onScreen(h), ["o-dwi"])
        XCTAssertFalse(h.desk.requests.contains(.keep), "sem anterior, nada sai do lugar")
        }
    }

    func testSagittalSeriesStartAtTheMiddleSliceOnlyOnce() throws {
        try onMain { h in
        load(h)
        let sagittal = IsiXImageGeometry(columns: 256, rows: 256, columnSpacing: 1, rowSpacing: 1, imagePosition: IsiXVector3(x: -90, y: -128, z: 128),
                                         rowDirection: IsiXVector3(x: 0, y: 1, z: 0), columnDirection: IsiXVector3(x: 0, y: 0, z: -1),
                                         sliceThickness: 1, sliceInterval: 1, sliceLocation: 0)
        h.context.stubDatabase.stubGeometries["h-t1"] = sagittal
        let viewer = try XCTUnwrap(try h.context.stubDatabase.openViewer(forSeries: "h-dwi"))
        try h.context.stubRun(NeuroLaudoPlugin.Command.protocolAuto, viewer: viewer)
        let t1 = try XCTUnwrap(h.context.stubViewers.first { $0.stubSeries.seriesInstanceUID == "h-t1" })
        XCTAssertEqual(try t1.currentPosition().slice, 15, "a leitura do sagital começa na linha média")
        XCTAssertEqual(try viewer.currentPosition().slice, 0, "o axial começa no primeiro corte")
        try t1.setCurrentSlice(0)
        try h.context.stubRun(NeuroLaudoPlugin.Command.protocolAuto, viewer: viewer)
        XCTAssertEqual(try t1.currentPosition().slice, 0, "quem voltou ao primeiro corte foi o usuário")
        // O IsiX mostra as sagitais da direita para a esquerda: algumas começam no último índice.
        let reversed = h.addViewer(modality: "MR", study: "hoje", series: "h-t1-gd", description: "t1_mprage_sag_GD")
        reversed.stubGeometry = sagittal
        try reversed.setCurrentSlice(39)
        h.context.stubEmit(.viewerOpened(reversed.id), kind: .viewerOpened)
        XCTAssertEqual(try reversed.currentPosition().slice, 20)
        }
    }

    /// Nas reformatações da GE, a primeira imagem está em outro plano: a do sagital é um axial, e a do axial, um sagital.
    func testTheReferenceImageDoesNotTellThePlane() throws {
        try onMain { h in
        load(h)
        let corner = IsiXVector3(x: -90, y: -128, z: 128), across = IsiXVector3(x: 1, y: 0, z: 0), back = IsiXVector3(x: 0, y: 1, z: 0)
        @MainActor func plane(_ row: IsiXVector3, _ column: IsiXVector3) -> IsiXImageGeometry {
            IsiXImageGeometry(columns: 256, rows: 256, columnSpacing: 1, rowSpacing: 1, imagePosition: corner, rowDirection: row, columnDirection: column,
                              sliceThickness: 1, sliceInterval: 1, sliceLocation: 0)
        }
        let sagittal = plane(back, IsiXVector3(x: 0, y: 0, z: -1)), axial = plane(across, back)
        let pixels = IsiXPixelData.float32(try IsiXPixelBuffer(width: 1, height: 1, samples: [0]))
        h.context.stubDatabase.stubGeometries["h-dwi"] = axial
        let viewer = try XCTUnwrap(try h.context.stubDatabase.openViewer(forSeries: "h-dwi"))
        try h.context.stubRun(NeuroLaudoPlugin.Command.protocolAuto, viewer: viewer)
        // O axial abre onde o outro axial está, e não no meio nem na imagem de referência, que é do plano do sagital já aberto.
        for (series, own, first, start) in [("h-t1-gd", sagittal, axial, 20), ("h-flair", axial, sagittal, 1)] {
            let window = h.addViewer(modality: "MR", study: "hoje", series: series, description: series)
            (window.stubGeometry, window.stubSlices) = (own, [(first, pixels)])
            try window.setCurrentSlice(0)
            h.context.stubEmit(.viewerOpened(window.id), kind: .viewerOpened)
            XCTAssertEqual(try window.currentPosition().slice, start, series)
        }
        }
    }

    /// Visto em uma cervical real: o IsiX abriu o exame pelo localizador, em uma imagem sagital longe do meio, e o T2 que tomou a janela
    /// dele começou naquela altura, no corte 16 de 18. Onde o localizador estava não diz por onde a leitura começa.
    func testTheSagittalThatTakesTheWindowOfTheLocalizerAlsoStartsAtTheMiddleSlice() throws {
        // As séries carregam na hora, ou só depois que o exame já foi arrumado.
        for isSlow in [false, true] {
        try onMain { h in
        load(h)
        h.settings.set(true, forKey: AutoOpen.settingsKey)
        let pixels = IsiXPixelData.float32(try IsiXPixelBuffer(width: 1, height: 1, samples: [0]))
        func sagittal(_ count: Int) -> [(geometry: IsiXImageGeometry, pixels: IsiXPixelData)] {
            (0..<count).map { slice in
                (IsiXImageGeometry(columns: 256, rows: 256, columnSpacing: 1, rowSpacing: 1, imagePosition: IsiXVector3(x: Double(slice) * 5 - 42, y: -128, z: 128),
                                   rowDirection: IsiXVector3(x: 0, y: 1, z: 0), columnDirection: IsiXVector3(x: 0, y: 0, z: -1), sliceThickness: 4,
                                   sliceInterval: 5, sliceLocation: 0), pixels)
            }
        }
        func series(_ uid: String, _ name: String, _ number: Int, _ count: Int) -> IsiXSeries {
            IsiXSeries(stubUID: uid, studyUID: "coluna", description: name, modality: "MR", number: number, imageCount: count)
        }
        h.context.stubDatabase.stubStudies.append(IsiXStudy(stubUID: "coluna", patientID: "P7", studyDescription: "RM COLUNA CERVICAL",
                                                            studyDate: Date(timeIntervalSince1970: 700 * 86_400), modalities: ["MR"]))
        h.context.stubDatabase.stubSeries = [series("c-loc", "localizer", 1, 10), series("c-t2", "T2 SAG", 2, 18), series("c-t1", "T1 SAG", 3, 18),
                                             series("c-ax", "Ax T2", 4, 40)]
        // O localizador, com a imagem à mostra em x = 33 mm.
        h.context.stubDatabase.stubSeriesSlices = ["c-loc": Array(sagittal(25).suffix(10)), "c-t2": sagittal(18), "c-t1": sagittal(18)]
        h.desk.onSwap = { [weak h] place, series in
            guard let h, let viewer = h.context.stubViewers.first(where: { $0.stubSeries.seriesInstanceUID == place.series }) else { return false }
            viewer.stubSeries.sliceCount = series == "c-ax" ? 40 : 18
            viewer.stubSlices = h.context.stubDatabase.stubSeriesSlices[series] ?? []
            // O corte que o IsiX escolhe: o mais próximo da imagem do localizador.
            try? viewer.setCurrentSlice(15)
            guard isSlow else {
                h.replace(viewer, series: series, study: place.study)
                return true
            }
            viewer.stubSeries.seriesInstanceUID = series
            h.context.stubDatabase.stubLoading = [viewer.id]
            return true
        }
        // E as janelas novas abrem na altura da que já está na tela.
        h.context.stubDatabase.stubFirstSlices = ["c-t1": 15]
        _ = try h.context.stubDatabase.openViewer(forSeries: "c-loc")
        let loading = h.context.stubDatabase.stubLoading ?? []
        XCTAssertEqual(loading.count, isSlow ? 3 : 0)
        h.context.stubDatabase.stubLoading = nil
        for id in loading { h.context.stubEmit(.viewerOpened(id), kind: .viewerOpened) }
        @MainActor func slice(_ uid: String) throws -> Int {
            let shown = h.context.stubViewers.first { $0.stubSeries.seriesInstanceUID == uid }
            return try XCTUnwrap(shown).currentPosition().slice
        }
        XCTAssertEqual(try slice("c-t2"), 9, "a janela do localizador")
        XCTAssertEqual(try slice("c-t1"), 9, "uma janela nova, que o IsiX abre onde a outra está")
        XCTAssertEqual(try slice("c-ax"), 0)
        // Depois disso, o corte é o que o usuário escolheu.
        let t2 = try XCTUnwrap(h.context.stubViewers.first { $0.stubSeries.seriesInstanceUID == "c-t2" })
        try t2.setCurrentSlice(4)
        try h.context.stubRun(NeuroLaudoPlugin.Command.protocolAuto, viewer: t2)
        XCTAssertEqual(try slice("c-t2"), 4)
        }
        }
    }

    /// Aberta à mão ao lado do exame arrumado, a sagital do anterior também começa na linha média: o primeiro corte é só ar.
    func testSagittalOfThePriorOpenedByHandStartsAtTheMiddleSlice() throws {
        try onMain { h in
        load(h)
        h.context.stubDatabase.stubGeometries["a-flair"] = IsiXImageGeometry(
            columns: 256, rows: 256, columnSpacing: 1, rowSpacing: 1, imagePosition: IsiXVector3(x: -90, y: -128, z: 128),
            rowDirection: IsiXVector3(x: 0, y: 1, z: 0), columnDirection: IsiXVector3(x: 0, y: 0, z: -1), sliceThickness: 1, sliceInterval: 1, sliceLocation: 0)
        let viewer = try XCTUnwrap(try h.context.stubDatabase.openViewer(forSeries: "h-dwi"))
        try h.context.stubRun(NeuroLaudoPlugin.Command.protocolAuto, viewer: viewer)
        XCTAssertEqual(try XCTUnwrap(try h.context.stubDatabase.openViewer(forSeries: "a-flair")).currentPosition().slice, 15)
        XCTAssertEqual(try XCTUnwrap(try h.context.stubDatabase.openViewer(forSeries: "a-dwi")).currentPosition().slice, 0, "o axial, no primeiro corte")
        }
    }

    // MARK: medir os dois exames

    /// Abre o par e devolve a janela de hoje e a de antes.
    @MainActor private func openPair(_ h: Harness) throws -> (now: IsiXViewer, before: IsiXViewer) {
        let now = try openToday(h)
        XCTAssertTrue(h.context.stubPress("u", viewer: now))
        return (now, try XCTUnwrap(h.context.stubViewers.last))
    }

    @MainActor private func draw(_ h: Harness, _ viewer: IsiXViewer, _ lines: [[Double]]) throws {
        let slice = try viewer.currentPosition().slice
        for l in lines { _ = h.addLine(viewer, l[0], l[1], l[2], l[3], slice: slice) }
    }

    func testMeasuringBothExamsWritesTheComparison() throws {
        try onMain { h in
        let pair = try openPair(h)
        try draw(h, pair.now, [[100, 100, 126, 100], [113, 90, 113, 110]])
        try draw(h, pair.before, [[100, 100, 120, 100], [110, 92, 110, 108]])
        // Vale de qualquer uma das duas janelas.
        for front in [pair.before, pair.now] {
            XCTAssertTrue(h.context.stubPress("g", viewer: front))
            let copied = try XCTUnwrap(h.presenter.copied.last)
            XCTAssertTrue(copied.hasSuffix(" em 28/10/1970)"), copied)
            let text = try XCTUnwrap(h.plugin.reports.book(for: "hoje")?.text(for: .dfStar))
            let old = try XCTUnwrap(copied.components(separatedBy: " (").last?.replacingOccurrences(of: " em 28/10/1970)", with: ""))
            let new = try XCTUnwrap(copied.components(separatedBy: " (").first)
            XCTAssertNotEqual(old, new)
            XCTAssertEqual(text, "Lesão: medindo \(new). No exame de 28/10/1970: \(old).")
        }
        XCTAssertNil(h.plugin.reports.book(for: "antes"), "a frase é do exame de hoje")
        XCTAssertEqual(h.plugin.reports.book(for: "hoje")?.ordered.count, 1, "medir de novo é a mesma lesão")
        }
    }

    func testMeasuringOnlyTodayHasNoComparison() throws {
        try onMain { h in
        let pair = try openPair(h)
        try draw(h, pair.now, [[100, 100, 126, 100], [113, 90, 113, 110]])
        XCTAssertTrue(h.context.stubPress("g", viewer: pair.now))
        XCTAssertFalse(try XCTUnwrap(h.presenter.copied.last).contains("("))
        }
    }

    func testMeasuringOnlyThePriorGivesItsSize() throws {
        try onMain { h in
        let pair = try openPair(h)
        try draw(h, pair.before, [[100, 100, 126, 100]])
        XCTAssertTrue(h.context.stubPress("g", viewer: pair.before))
        XCTAssertFalse(try XCTUnwrap(h.presenter.copied.last).contains("("))
        XCTAssertNil(h.plugin.reports.book(for: "hoje"))
        }
    }

    /// Outra lesão ou outra medida no exame anterior não é comparada com esta.
    func testDifferentMeasuresAreNotCompared() throws {
        try onMain { h in
        let pair = try openPair(h)
        try draw(h, pair.now, [[40, 200, 160, 200], [80, 180, 122, 180]])
        try draw(h, pair.before, [[100, 100, 126, 100]])
        try h.context.stubRun(NeuroLaudoPlugin.Command.evans, viewer: pair.now)
        XCTAssertFalse(try XCTUnwrap(h.presenter.copied.last).contains("No exame de"))
        try draw(h, pair.before, [[40, 200, 160, 200], [80, 180, 122, 180]])
        try h.context.stubRun(NeuroLaudoPlugin.Command.evans, viewer: pair.now)
        XCTAssertFalse(try XCTUnwrap(h.presenter.copied.last).contains("No exame de"), "três linhas: o Evans do anterior não é claro")
        }
    }

    func testCallosalAngleOfBothExams() throws {
        try onMain { h in
        let pair = try openPair(h)
        for viewer in [pair.now, pair.before] { viewer.stubGeometry = Harness.coronalGeometry }
        h.addAngle(pair.now, [(110, 60), (140, 100), (170, 60)], slice: try pair.now.currentPosition().slice)
        h.addAngle(pair.before, [(100, 70), (140, 100), (180, 70)], slice: try pair.before.currentPosition().slice)
        for front in [pair.now, pair.before] {
            XCTAssertTrue(h.context.stubPress("g", viewer: front))
            XCTAssertEqual(h.presenter.copied.last,
                           "Sistema ventricular: ângulo caloso de 74° (reduzido, abaixo de 90°). No exame de 28/10/1970: 106°.")
        }
        }
    }

    func testEvansOfBothExams() throws {
        try onMain { h in
        let pair = try openPair(h)
        try draw(h, pair.now, [[40, 200, 160, 200], [80, 180, 122, 180]])
        try draw(h, pair.before, [[40, 200, 160, 200], [80, 180, 116, 180]])
        try h.context.stubRun(NeuroLaudoPlugin.Command.evans, viewer: pair.now)
        XCTAssertEqual(h.presenter.copied.last,
                       "Sistema ventricular: índice de Evans de 0,35 (acima de 0,30, sugerindo ventriculomegalia). No exame de 28/10/1970: 0,30.")
        }
    }

    /// Com a janela do exame anterior ativa, os comandos sobre o exame valem para o de hoje.
    func testExamCommandsWorkFromThePriorWindow() throws {
        try onMain { h in
        let pair = try openPair(h)
        try draw(h, pair.now, [[40, 200, 160, 200], [80, 180, 122, 180]])
        try h.context.stubRun(NeuroLaudoPlugin.Command.evans, viewer: pair.now)
        h.presenter.copied = []
        XCTAssertTrue(h.context.stubPress("f", viewer: pair.before))
        XCTAssertEqual(h.presenter.copied.last, h.plugin.reports.book(for: "hoje")?.text(for: .dfStar))
        XCTAssertEqual(h.context.stubViewers.last?.id, pair.before.id, "o anterior é a janela da frente")
        XCTAssertTrue(h.plugin.panelState().lines.contains { $0.label == "Evans" })
        for _ in 0..<2 {
            XCTAssertTrue(h.context.stubPress("n", viewer: pair.before))
            XCTAssertTrue(h.context.stubPress("x", viewer: pair.before))
        }
        XCTAssertEqual(h.presenter.shown.last?.title, "Exame concluído")
        XCTAssertEqual(onScreen(h), [])
        }
    }

    /// A marca de outra sessão só entra na comparação se estiver no mesmo lugar.
    func testSavedMarkOfThePriorIsUsedOnlyInTheSamePlace() throws {
        for (shift, isCompared) in [(6.0, true), (60.0, false)] {
            try onMain { h in
            let pair = try openPair(h)
            try draw(h, pair.before, [[100 + shift, 100, 120 + shift, 100], [110 + shift, 92, 110 + shift, 108]])
            for index in pair.before.stubROIs.indices { pair.before.stubROIs[index].name = "Lesão 1" }
            try draw(h, pair.now, [[100, 100, 126, 100], [113, 90, 113, 110]])
            XCTAssertTrue(h.context.stubPress("g", viewer: pair.now))
            XCTAssertEqual(try XCTUnwrap(h.presenter.copied.last).contains("28/10/1970"), isCompared, "deslocamento de \(shift)")
            }
        }
    }

    /// As marcas ficam no IsiX depois de fechado: a lesão nova não repete o número delas.
    func testLesionNumberDoesNotRepeatASavedMark() throws {
        try onMain { h in
        let viewer = try openToday(h)
        try draw(h, viewer, [[20, 20, 40, 20]])
        viewer.stubROIs[0].name = "Lesão 3"
        try draw(h, viewer, [[100, 100, 126, 100]])
        XCTAssertTrue(h.context.stubPress("g", viewer: viewer))
        XCTAssertEqual(viewer.stubROIs.map(\.name), ["Lesão 3", "Lesão 4"])
        }
    }
}
