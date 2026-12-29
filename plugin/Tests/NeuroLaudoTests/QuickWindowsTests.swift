import XCTest
import IsiXPluginKit
@testable import NeuroLaudo

/// O IsiX rearruma as janelas, com uma animação que trava a tela, a cada série que abre. O complemento abre todas e arruma uma vez.
final class QuickWindowsTests: XCTestCase {
    private func onMain(_ body: @MainActor (Harness) throws -> Void) throws {
        try MainActor.assumeIsolated { try body(Harness()) }
    }

    private func defaults() throws -> UserDefaults {
        let name = "neurolaudo-janelas-\(UUID().uuidString)"
        let own = try XCTUnwrap(UserDefaults(suiteName: name))
        addTeardownBlock { UserDefaults.standard.removePersistentDomain(forName: name) }
        return own
    }

    func testPreferenceIsOffOnlyWhileTheWorkRuns() throws {
        let own = try defaults()
        own.set(true, forKey: QuickWindows.tiling)
        let inside = QuickWindows.without([QuickWindows.tiling], in: own) { own.bool(forKey: QuickWindows.tiling) }
        XCTAssertFalse(inside)
        XCTAssertTrue(own.bool(forKey: QuickWindows.tiling))
        // Um trabalho dentro do outro, e um que falha.
        struct Failure: Error {}
        try QuickWindows.without([QuickWindows.tiling], in: own) {
            func fail() throws { throw Failure() }
            XCTAssertThrowsError(try QuickWindows.without([QuickWindows.tiling], in: own, fail))
            XCTAssertFalse(own.bool(forKey: QuickWindows.tiling))
        }
        XCTAssertTrue(own.bool(forKey: QuickWindows.tiling))
    }

    /// Nada é gravado: se o programa fechar no meio, a preferência do usuário continua como ele deixou.
    func testNothingIsStored() throws {
        let name = "neurolaudo-janelas-\(UUID().uuidString)"
        let own = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { UserDefaults.standard.removePersistentDomain(forName: name) }
        own.set(true, forKey: QuickWindows.tiling)
        QuickWindows.without([QuickWindows.tiling, QuickWindows.sliding], in: own) {
            let stored = own.persistentDomain(forName: name)
            XCTAssertEqual(stored?[QuickWindows.tiling] as? Bool, true)
            XCTAssertNil(stored?[QuickWindows.sliding])
        }
    }

    func testWindowsStopSlidingWhileThePluginIsActive() throws {
        let own = try defaults()
        own.register(defaults: [QuickWindows.sliding: "1"])
        QuickWindows.stopSliding(in: own)
        XCTAssertFalse(own.bool(forKey: QuickWindows.sliding))
        QuickWindows.resumeSliding(in: own)
        XCTAssertTrue(own.bool(forKey: QuickWindows.sliding))
    }

    func testAllSeriesOpenBeforeTheWindowsAreArranged() throws {
        try onMain { h in
            h.loadStudies()
            var tilingWhileOpening: [Bool] = []
            h.context.stubDatabase.stubWillOpen = { _ in tilingWhileOpening.append(UserDefaults.standard.bool(forKey: QuickWindows.tiling)) }
            UserDefaults.standard.set(true, forKey: QuickWindows.tiling)
            defer { UserDefaults.standard.removeObject(forKey: QuickWindows.tiling) }
            h.context.stubDatabase.stubSelection = IsiXDatabaseSelection(stubStudies: [h.context.stubDatabase.stubStudies[0]])
            try h.context.stubRun(NeuroLaudoPlugin.Command.protocolAuto)
            XCTAssertGreaterThan(tilingWhileOpening.count, 1)
            XCTAssertFalse(tilingWhileOpening.contains(true))
            XCTAssertEqual(h.desk.requests, [.tile])
            XCTAssertTrue(UserDefaults.standard.bool(forKey: QuickWindows.tiling))
        }
    }

    /// O IsiX olha as teclas apertadas ao abrir uma série: Option pede um intervalo de cortes, Control abre em 4D. As teclas
    /// de um atalho com ⌃⌥ ainda estão apertadas quando o comando começa.
    func testKeysOfTheShortcutAreLetGoBeforeOpening() throws {
        try onMain { h in
            h.loadStudies()
            var heldWhileOpening: [Bool] = []
            h.context.stubDatabase.stubWillOpen = { _ in heldWhileOpening.append(h.desk.holdsKeys) }
            h.desk.holdsKeys = true
            h.context.stubDatabase.stubSelection = IsiXDatabaseSelection(stubStudies: [h.context.stubDatabase.stubStudies[0]])
            try h.context.stubRun(NeuroLaudoPlugin.Command.protocolAuto)
            XCTAssertGreaterThan(heldWhileOpening.count, 1)
            XCTAssertFalse(heldWhileOpening.contains(true))
        }
    }

    /// Uma série que o IsiX não consegue abrir não impede as outras.
    func testOneSeriesThatDoesNotOpenDoesNotStopTheOthers() throws {
        try onMain { h in
            h.loadStudies()
            h.context.stubDatabase.stubUnopenable = ["s1-dwi"]
            let exam = try XCTUnwrap(h.plugin.autoOpen).quietly { try ProtocolCommands.apply(context: h.context, studyUID: "study-1") }
            XCTAssertEqual(h.context.stubDatabase.stubOpened, ["s1-flair", "s1-adc", "s1-t1"])
            XCTAssertEqual(exam.opened, ["t2_tirm_tra_dark-fluid", "ep2d_diff_3scan_trace_p2_ADC", "t1_mprage_sag_p2_iso"])
            XCTAssertTrue(exam.outcome.text.contains("O IsiX não abriu: ep2d_diff_3scan_trace_p2."), exam.outcome.text)
        }
    }

    func testWhenNoSeriesOpensTheErrorIsShown() throws {
        try onMain { h in
            h.loadStudies()
            h.context.stubDatabase.stubUnopenable = Set(h.context.stubDatabase.stubSeries.map(\.seriesInstanceUID))
            XCTAssertThrowsError(try ProtocolCommands.apply(context: h.context, studyUID: "study-1"))
        }
    }
}
