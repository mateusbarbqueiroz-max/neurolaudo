import XCTest
import IsiXPluginKit
@testable import NeuroLaudo

/// A arrumação que o usuário guarda: quais séries abrem, e em que lugar, para cada tipo de exame.
final class ArrangementTests: XCTestCase {
    private typealias Command = NeuroLaudoPlugin.Command

    private func onMain(_ body: @MainActor (Harness) throws -> Void) throws {
        try MainActor.assumeIsolated { try body(Harness()) }
    }

    private func series(_ uid: String, _ description: String) -> SeriesInfo {
        SeriesInfo(uid: uid, description: description, modality: "MR", imageCount: 30)
    }

    // MARK: a escolha guardada

    func testSavedArrangementChoosesAndOrders() throws {
        let brain = try XCTUnwrap(NeuroProtocols.all.first { $0.id == "protocolo-rm-encefalo" })
        let exam = [series("t1", "SAG T1 MPRAGE"), series("flair", "AX FLAIR"), series("dwi", "AX DWI b1000"), series("adc", "AX ADC")]
        let factory = NeuroProtocols.select(brain, from: exam)
        XCTAssertEqual(factory.series.map(\.uid), ["flair", "dwi", "adc", "t1"])
        XCTAssertEqual(factory.labels, ["FLAIR", "difusão", "ADC", "T1"])
        let saved = SavedArrangement(shown: ["difusão", "ADC", "FLAIR"], leftOut: ["T1"])
        XCTAssertEqual(factory.arranged(by: saved).series.map(\.uid), ["dwi", "adc", "flair"])
        XCTAssertEqual(factory.arranged(by: nil), factory)
        // Um exame com uma série que não existia quando o usuário guardou: ela abre, depois das escolhidas.
        let contrast = NeuroProtocols.select(brain, from: exam + [series("gd", "SAG T1 MPRAGE GD")])
        XCTAssertEqual(contrast.arranged(by: saved).series.map(\.uid), ["dwi", "adc", "flair", "gd"])
        // A falta do que ele deixou de fora não é avisada; a do resto, sim.
        XCTAssertEqual(factory.missing, ["SWI ou T2*", "T2"])
        XCTAssertEqual(factory.arranged(by: SavedArrangement(shown: ["FLAIR"], leftOut: ["T2"])).missing, ["SWI ou T2*"])
        // Nenhuma das escolhidas neste exame: vale o protocolo de fábrica.
        XCTAssertEqual(factory.arranged(by: SavedArrangement(shown: ["T2"], leftOut: ["FLAIR", "difusão", "ADC", "T1"])), factory)
    }

    func testSavedArrangementAsText() {
        let saved = SavedArrangement(shown: ["T2 sagital", "SWI ou T2*"], leftOut: ["T1"])
        XCTAssertEqual(SavedArrangement(text: saved.text), saved)
        XCTAssertEqual(SavedArrangement(text: "FLAIR#"), SavedArrangement(shown: ["FLAIR"], leftOut: []))
        XCTAssertNil(SavedArrangement(text: ""))
        XCTAssertNil(SavedArrangement(text: "#T1"))
    }

    func testEveryPositionHasItsOwnName() {
        for proto in NeuroProtocols.all {
            let labels = proto.slots.map(\.label)
            XCTAssertEqual(Set(labels).count, labels.count, proto.id)
            XCTAssertFalse(labels.contains { $0.contains("|") || $0.contains("#") }, proto.id)
        }
    }

    func testReadingOrderFollowsRowsAndColumns() {
        // Como o IsiX deixa sete janelas: quatro em cima (a última ocupa as duas linhas) e três embaixo. A origem é embaixo.
        let top = (0..<3).map { CGRect(x: 119 + 450 * Double($0), y: 541, width: 450, height: 441) }
        let tall = CGRect(x: 1469, y: 0, width: 450, height: 982)
        let bottom = (0..<3).map { CGRect(x: 119 + 450 * Double($0), y: 0, width: 450, height: 541) }
        let frames = [bottom[1], tall, top[2], top[0], bottom[0], top[1], bottom[2]]
        XCTAssertEqual(ScreenOrder.reading(frames.map { (screen: 0, frame: $0) }), [3, 5, 2, 1, 4, 0, 6])
        // A tela da esquerda vem antes.
        XCTAssertEqual(ScreenOrder.reading([(screen: 1, frame: top[0]), (screen: 0, frame: top[1])]), [1, 0])
        XCTAssertEqual(ScreenOrder.reading([]), [])
    }

    // MARK: o comando

    @MainActor private func open(_ h: Harness, _ series: String) throws -> IsiXViewer {
        try XCTUnwrap(h.context.stubDatabase.openViewer(forSeries: series))
    }

    @MainActor private func loadTwoExams(_ h: Harness) {
        h.loadStudies()
        h.context.stubDatabase.stubSeries += [
            IsiXSeries(stubUID: "o-dwi", studyUID: "other", description: "ep2d_diff_3scan_trace_p2", modality: "MR", imageCount: 60),
            IsiXSeries(stubUID: "o-adc", studyUID: "other", description: "ep2d_diff_3scan_trace_p2_ADC", modality: "MR", imageCount: 30),
            IsiXSeries(stubUID: "o-t1", studyUID: "other", description: "t1_mprage_sag_p2_iso", modality: "MR", imageCount: 176),
        ]
    }

    func testTheNextExamOpensAsTheUserLeftThisOne() throws {
        try onMain { h in
            loadTwoExams(h)
            let flair = try open(h, "s1-flair")
            XCTAssertEqual(h.desk.order.map(\.series), ["s1-flair", "s1-dwi", "s1-adc", "s1-t1"])
            // O usuário fechou o T1 e pôs a difusão no primeiro lugar.
            h.desk.onScreen = ["s1-dwi", "s1-adc", "s1-flair"].map { SeriesPlace(study: "study-1", series: $0) }
            try h.context.stubRun(Command.saveArrangement, viewer: flair)
            let said = try XCTUnwrap(h.presenter.shown.last)
            XCTAssertEqual(said.title, "RM de encéfalo")
            XCTAssertTrue(said.text.contains("difusão, ADC, FLAIR"), said.text)
            XCTAssertTrue(said.text.contains("K abre o resto: T1"), said.text)
            XCTAssertNil(said.copied)
            for viewer in h.context.stubViewers { h.context.stubClose(viewer) }
            h.context.stubDatabase.stubOpened = []
            _ = try open(h, "o-flair")
            XCTAssertEqual(h.context.stubDatabase.stubOpened, ["o-flair", "o-dwi", "o-adc"])
            XCTAssertEqual(h.desk.order.map(\.series), ["o-dwi", "o-adc", "o-flair", "o-t1"], "o T1, se for aberto, vem depois")
            // K traz o que ficou de fora.
            h.context.stubDatabase.stubOpened = []
            try h.context.stubRun(Command.protocolAuto, viewer: try XCTUnwrap(h.context.stubViewers.first))
            XCTAssertEqual(h.context.stubDatabase.stubOpened, ["o-t1"])
        }
    }

    func testTheSameCommandGoesBackToTheFactoryArrangement() throws {
        try onMain { h in
            loadTwoExams(h)
            let flair = try open(h, "s1-flair")
            h.desk.onScreen = ["s1-dwi", "s1-flair"].map { SeriesPlace(study: "study-1", series: $0) }
            try h.context.stubRun(Command.saveArrangement, viewer: flair)
            try h.context.stubRun(Command.saveArrangement, viewer: flair)
            XCTAssertTrue(try XCTUnwrap(h.presenter.shown.last?.text).contains("de fábrica"))
            for viewer in h.context.stubViewers { h.context.stubClose(viewer) }
            h.context.stubDatabase.stubOpened = []
            _ = try open(h, "o-flair")
            XCTAssertEqual(h.context.stubDatabase.stubOpened, ["o-flair", "o-dwi", "o-adc", "o-t1"])
        }
    }

    func testArrangementNeedsWindowsOfTheProtocol() throws {
        try onMain { h in
            loadTwoExams(h)
            let loc = try open(h, "s1-loc")
            h.desk.onScreen = [SeriesPlace(study: "study-1", series: "s1-loc")]
            XCTAssertTrue(try h.problem(Command.saveArrangement, viewer: loc).contains("protocolo"))
        }
    }

    /// Aberto por uma série que o usuário deixou de fora, a janela dela passa a mostrar a primeira das escolhidas, e a série não
    /// conta como vista.
    func testTheFirstSeriesOfTheExamGivesItsWindowIfItWasLeftOut() throws {
        try onMain { h in
            loadTwoExams(h)
            for index in h.context.stubDatabase.stubSeries.indices {
                h.context.stubDatabase.stubSeries[index].seriesNumber = index
            }
            h.settings.set(SavedArrangement(shown: ["FLAIR", "ADC"], leftOut: ["difusão", "T1"]).text,
                           forKey: SavedArrangement.key("protocolo-rm-encefalo"))
            h.desk.onSwap = { [weak h] place, series in
                guard let h, let viewer = h.context.stubViewers.first(where: { $0.stubSeries.seriesInstanceUID == place.series }) else { return false }
                h.replace(viewer, series: series, study: place.study)
                return true
            }
            let first = h.context.stubDatabase.stubSeries.firstIndex { $0.seriesInstanceUID == "s1-dwi" }!
            h.context.stubDatabase.stubSeries[first].seriesNumber = -1
            _ = try open(h, "s1-dwi")
            XCTAssertEqual(h.context.stubViewers.compactMap(\.stubSeries.seriesInstanceUID), ["s1-flair", "s1-adc"])
            XCTAssertEqual(h.plugin.missedSeries(of: "study-1").map(\.uid).sorted(), ["s1-dwi", "s1-t1"])
        }
    }
}
