import XCTest
import IsiXPluginKit
@testable import NeuroLaudo

/// A média de uma área desenhada: densidade na TC, ADC no mapa de difusão, razão de sinal nas outras séries.
final class AreaTests: XCTestCase {
    private func onMain(_ body: @MainActor (Harness) throws -> Void) throws {
        try MainActor.assumeIsolated { try body(try Harness()) }
    }

    @MainActor private func press(_ h: Harness, _ keys: String, _ viewer: IsiXViewer) {
        for key in keys { XCTAssertTrue(h.context.stubPress(String(key), viewer: viewer)) }
    }

    @MainActor private func shown(_ h: Harness) throws -> String { try XCTUnwrap(h.presenter.shown.last).text }

    // MARK: o cálculo

    func testWordsOfADensity() {
        XCTAssertEqual(AreaResult(quantity: .density, mean: 61.6).fragment, "densidade média de 62 UH")
        XCTAssertEqual(AreaResult(quantity: .density, mean: -84.7).fragment, "densidade média de -85 UH")
        XCTAssertEqual(AreaResult(quantity: .density, mean: 61.6, opposite: 35.2).fragment, "densidade média de 62 UH (35 UH no lado contralateral)")
    }

    func testWordsOfAnADC() {
        XCTAssertEqual(AreaResult(quantity: .adc(scale: 0.001), mean: 452).fragment, "ADC médio de 0,45 x 10-3 mm²/s")
        XCTAssertEqual(AreaResult(quantity: .adc(scale: 0.001), mean: 452, opposite: 804).fragment,
                       "ADC médio de 0,45 x 10-3 mm²/s (0,80 no lado contralateral; razão de 0,56)")
        // Sem a unidade, só vale a razão.
        XCTAssertNil(AreaResult(quantity: .adc(scale: nil), mean: 12).fragment)
        XCTAssertTrue(AreaResult(quantity: .adc(scale: nil), mean: 12).summary.contains("unidade do aparelho"))
        XCTAssertEqual(AreaResult(quantity: .adc(scale: nil), mean: 12, opposite: 24).fragment, "razão de 0,50 em relação ao lado contralateral")
    }

    func testWordsOfASignal() {
        XCTAssertNil(AreaResult(quantity: .signal, mean: 312).fragment)
        XCTAssertTrue(AreaResult(quantity: .signal, mean: 312).summary.contains("lado contralateral"))
        XCTAssertEqual(AreaResult(quantity: .signal, mean: 312, opposite: 170).fragment, "razão de 1,84 em relação ao lado contralateral")
        XCTAssertNil(AreaResult(quantity: .signal, mean: 312, opposite: 0).fragment)
    }

    /// Cada aparelho grava o mapa em uma unidade; o encéfalo, com cerca de 0,8 x 10-3 mm²/s, diz qual é.
    func testTheUnitOfTheMap() throws {
        for (median, scale) in [(820.0, 0.001), (81, 0.01), (0.79, 1), (0.00083, 1000)] {
            XCTAssertEqual(try XCTUnwrap(AreaResult.adcScale(median: median)), scale, accuracy: 1e-9)
        }
        XCTAssertNil(AreaResult.adcScale(median: 12))
        XCTAssertNil(AreaResult.adcScale(median: 0))
    }

    // MARK: pela tecla G

    func testDensityOfAnArea() throws {
        try onMain { h in
        let viewer = h.addViewer()
        h.addArea(viewer, 60, 100, 72, 112, mean: 62, selected: true)
        press(h, "g", viewer)
        XCTAssertEqual(h.presenter.copied.last, "densidade média de 62 UH")
        XCTAssertTrue(try shown(h).contains("Desvio padrão: 8 UH. Área: 1,2 cm²."))
        XCTAssertNil(h.plugin.reports.book(for: "study-1"), "o complemento não sabe de que é a área: nada entra no texto do exame")
        // A mesma área do outro lado (o meio da imagem é x = 256).
        h.addArea(viewer, 440, 101, 452, 113, mean: 35)
        press(h, "g", viewer)
        XCTAssertEqual(h.presenter.copied.last, "densidade média de 62 UH (35 UH no lado contralateral)")
        }
    }

    func testTwoAreasThatAreNotMirroredAreTwoMeasures() throws {
        try onMain { h in
        let viewer = h.addViewer()
        h.addArea(viewer, 60, 100, 72, 112, mean: 62)
        h.addArea(viewer, 90, 140, 102, 152, mean: 40, selected: true)
        press(h, "g", viewer)
        XCTAssertEqual(h.presenter.copied.last, "densidade média de 40 UH", "a que está selecionada, a última desenhada")
        // Com três, as duas selecionadas.
        h.addArea(viewer, 440, 100, 452, 112, mean: 31)
        for i in 0..<3 { viewer.stubROIs[i].isSelected = i != 1 }
        press(h, "g", viewer)
        XCTAssertEqual(h.presenter.copied.last, "densidade média de 62 UH (31 UH no lado contralateral)")
        }
    }

    func testADC() throws {
        try onMain { h in
        let viewer = h.addViewer(modality: "MR", description: "ep2d_diff_ADC")
        let side = viewer.stubGeometry.columns
        viewer.stubSlices = Array(repeating: (viewer.stubGeometry, .float32(try IsiXPixelBuffer(
            width: side, height: side, samples: (0..<side * side).map { $0 % 3 == 0 ? 0 : Float(700 + $0 % 250) }))), count: 40)
        h.addArea(viewer, 60, 100, 72, 112, mean: 452)
        h.addArea(viewer, 440, 100, 452, 112, mean: 804, selected: true)
        press(h, "g", viewer)
        XCTAssertEqual(h.presenter.copied.last, "ADC médio de 0,45 x 10-3 mm²/s (0,80 no lado contralateral; razão de 0,56)")
        }
    }

    func testSignalAsksForTheOtherSide() throws {
        try onMain { h in
        let viewer = h.addViewer(modality: "MR", description: "AX T2")
        h.addArea(viewer, 60, 100, 72, 112, mean: 312, selected: true)
        let copies = h.presenter.copied.count
        press(h, "g", viewer)
        XCTAssertEqual(h.presenter.copied.count, copies)
        XCTAssertTrue(try shown(h).contains("Desenhe outra área"))
        h.addArea(viewer, 440, 100, 452, 112, mean: 170)
        press(h, "g", viewer)
        XCTAssertEqual(h.presenter.copied.last, "razão de 1,84 em relação ao lado contralateral")
        }
    }

    /// Um mapa de perfusão da TC não está em UH: vale a razão entre os dois lados.
    func testPerfusionMapGivesTheRatio() throws {
        try onMain { h in
        for (modality, description) in [("CT", "PERFUSAO rCBV"), ("MR", "relCBV")] {
            let viewer = h.addViewer(modality: modality, series: description, description: description)
            h.addArea(viewer, 60, 100, 72, 112, mean: 52)
            h.addArea(viewer, 440, 100, 452, 112, mean: 20, selected: true)
            press(h, "g", viewer)
            XCTAssertEqual(h.presenter.copied.last, "razão de 2,60 em relação ao lado contralateral", description)
            XCTAssertTrue(try shown(h).hasPrefix("Valor médio de 52; no lado contralateral, 20."), description)
        }
        }
    }

    /// Com linhas por medir no mesmo corte, elas vêm primeiro; o G seguinte mede a área, que continua selecionada.
    func testLinesComeBeforeTheArea() throws {
        try onMain { h in
        let viewer = h.addViewer()
        h.addLine(viewer, 60, 100, 90, 100)
        h.addArea(viewer, 60, 100, 72, 112, mean: 62, selected: true)
        press(h, "g", viewer)
        XCTAssertEqual(h.presenter.copied.last, "3,0 cm")
        press(h, "g", viewer)
        XCTAssertEqual(h.presenter.copied.last, "densidade média de 62 UH")
        // Sem a área selecionada, G refaz a lesão.
        viewer.stubROIs[1].isSelected = false
        press(h, "g", viewer)
        XCTAssertEqual(h.presenter.copied.last, "3,0 cm")
        }
    }

    func testAreaInTheWindowBeside() throws {
        try onMain { h in
        let ct = h.addViewer(), other = h.addViewer(series: "osso")
        h.addArea(ct, 60, 100, 72, 112, mean: 62)
        press(h, "g", other)
        XCTAssertEqual(h.presenter.copied.last, "densidade média de 62 UH")
        }
    }

    /// O IsiX não dá aos complementos os pixels do MPR.
    func testAreaInTheMPRSaysWhereToReadTheValue() throws {
        try onMain { h in
        let viewer = h.addViewer()
        h.context.stubMPRWindows = [IsiXMPRWindow(stubSnapshot: IsiXMPRSnapshot(stubSource: viewer.id, planes: [
            IsiXMPRPlane(stubIndex: 0, geometry: viewer.stubGeometry,
                         measurements: [h.mark(viewer.stubGeometry, .oval, "Oval", [(60, 100), (72, 112)], selected: true)]),
        ]))]
        h.desk.isReconstructionInFront = true
        XCTAssertTrue(try h.problem(NeuroLaudoPlugin.Command.measure).contains("aparece na própria marca"))
        }
    }
}
