import XCTest
import IsiXPluginKit
@testable import NeuroLaudo

/// O autoteste que roda dentro do IsiX no servidor Mac, aqui contra a imitação
/// do kit: garante que ele mesmo está certo antes de servir de prova lá.
final class SelfTestTests: XCTestCase {
    func testEveryCheckPassesAndNothingIsLeftOnTheImage() throws {
        try MainActor.assumeIsolated {
            let h = try Harness(selfTest: true)
            let viewer = h.addViewer(spacing: 0.8, interval: 2.5)
            let checks = try SelfTest.run(in: viewer)
            XCTAssertEqual(checks.map(\.name), ["comprimento", "Evans", "linha média", "hematoma", "corpo caloso", "ângulo", "tonsilas", "área", "janela", "texto para o laudo"])
            for check in checks { XCTAssertTrue(check.passed, check.line) }
            XCTAssertTrue(viewer.stubROIs.isEmpty)
            // A janela que estava antes é devolvida.
            XCTAssertEqual(viewer.stubWindowLevel, IsiXWindowLevel(center: 40, width: 400))
        }
    }

    func testCommandExistsOnlyWhenAskedFor() throws {
        try MainActor.assumeIsolated {
            let normal = try Harness()
            XCTAssertFalse(normal.context.stubCommands.contains { $0.command.id == NeuroLaudoPlugin.Command.selfTest })
            let ci = try Harness(selfTest: true)
            XCTAssertEqual(ci.context.stubCommands.count, normal.context.stubCommands.count + 3)
            let viewer = ci.addViewer()
            try ci.context.stubRun(NeuroLaudoPlugin.Command.selfTestMiddle)
            XCTAssertEqual(try viewer.series().currentSlice, 20)
            try ci.context.stubRun(NeuroLaudoPlugin.Command.selfTest)
        }
    }

    /// O IsiX guarda as marcas em uma série própria. Aberta, ela vira a da frente, e o MPR para em uma pergunta.
    func testHematomaCheckLeavesTheMarksSeriesClosed() throws {
        try MainActor.assumeIsolated {
            let h = try Harness(selfTest: true)
            h.settings.set(false, forKey: AutoOpen.settingsKey)
            h.context.stubDatabase.stubSeries = [("ax", "Axial 2.5mm", "CT", 40), ("cor", "Coronal 2.4mm", "CT", 40), ("marcas", "OsiriX ROI SR", "SR", 1)]
                .map { IsiXSeries(stubUID: $0.0, studyUID: "tc", description: $0.1, modality: $0.2, imageCount: $0.3) }
            let front = try XCTUnwrap(try h.context.stubDatabase.openViewer(forSeries: "ax"))
            XCTAssertFalse(try SelfTest.hematoma(front: front, context: h.context).passed)
            XCTAssertEqual(h.context.stubViewers.compactMap(\.stubSeries.seriesInstanceUID), ["ax", "cor"])
        }
    }

    func testReportsFailureInsteadOfPassingSilently() throws {
        try MainActor.assumeIsolated {
            let h = try Harness(selfTest: true)
            let viewer = h.addViewer(spacing: 0.5, interval: 2)
            let blood = try XCTUnwrap(try SelfTest.run(in: viewer).first { $0.name == "hematoma" })
            XCTAssertTrue(blood.passed, blood.line)
            // Uma conferência que não bate aparece como FALHOU na linha do registro.
            XCTAssertTrue(SelfTest.Check(name: "x", passed: false, detail: "y").line.contains("FALHOU"))
        }
    }
}
