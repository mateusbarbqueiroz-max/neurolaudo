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

    func testComparePutsTheSameSequenceBesideAndSaysHowToGoOn() throws {
        try onMain { h in
        let viewer = try openToday(h)
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        XCTAssertEqual(onScreen(h), ["h-dwi", "a-dwi"])
        XCTAssertEqual(h.desk.requests, [.keep, .pair(SeriesPlace(study: "hoje", series: "h-dwi"), SeriesPlace(study: "antes", series: "a-dwi"))])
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
}
