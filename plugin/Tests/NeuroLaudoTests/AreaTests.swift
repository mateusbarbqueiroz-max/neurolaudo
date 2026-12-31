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

    /// O meio vem das bordas da cabeça, que quase nunca está no centro da imagem.
    func testTheMiddleOfTheHead() throws {
        func image(_ head: Range<Int>, _ inside: Float, _ outside: (Int) -> Float) -> [Float] {
            (0..<200 * 40).map { head.contains($0 % 200) ? inside : outside($0) }
        }
        // TC: ar fora da cabeça e um pixel solto de ruído perto da borda da imagem.
        let head = image(60..<160, 30) { $0 % 200 == 5 ? 900 : -1000 }
        XCTAssertEqual(try XCTUnwrap(AreaResult.middleColumn(head, width: 200, row: 20, isCT: true)), 109.5, accuracy: 0.01)
        XCTAssertEqual(try XCTUnwrap(AreaResult.middleColumn(head, width: 200, row: 0, isCT: true)), 109.5, accuracy: 0.01, "na borda da imagem")
        // RM: o fundo tem um pouco de sinal.
        let noisy = image(30..<120, 400) { Float($0 % 23) }
        XCTAssertEqual(try XCTUnwrap(AreaResult.middleColumn(noisy, width: 200, row: 20, isCT: false)), 74.5, accuracy: 0.01)
        XCTAssertNil(AreaResult.middleColumn(image(0..<0, 0) { _ in -1000 }, width: 200, row: 20, isCT: true))
        XCTAssertNil(AreaResult.middleColumn([], width: 0, row: 0, isCT: true))
    }

    func testAnAreaOnTheMidlineHasNoOtherSide() {
        func gap(_ a: Double, _ b: Double) -> Double? { AreaResult.mirrorGap(Vec3(x: a, y: 0, z: 0), Vec3(x: b, y: 5, z: 0), middle: 0) }
        for (a, b) in [(0.0, 35.0), (1, 16), (-10, 50), (20, 60)] { XCTAssertNil(gap(a, b), "\(a) e \(b)") }
        for (a, b) in [(-20.0, 24.0), (-8, 10), (60, -45)] { XCTAssertNotNil(gap(a, b), "\(a) e \(b)") }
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
        XCTAssertEqual(viewer.stubROIs.map(\.name), ["Área medida", "Lado contralateral"])
        }
    }

    /// A cabeça fora do centro da imagem: vale o meio dela. Uma área na linha média não tem lado contralateral.
    func testHeadOffTheCentreOfTheImage() throws {
        try onMain { h in
        let viewer = h.addViewer(), side = viewer.stubGeometry.columns
        let samples: [Float] = (0..<side * side).map { (60..<360).contains($0 % side) ? 30 : -1000 }
        viewer.stubSlices = Array(repeating: (viewer.stubGeometry, .float32(try IsiXPixelBuffer(width: side, height: side, samples: samples))), count: 40)
        h.addArea(viewer, 120, 200, 132, 212, mean: 62)
        h.addArea(viewer, 287, 200, 299, 212, mean: 35, selected: true)
        press(h, "g", viewer)
        XCTAssertEqual(h.presenter.copied.last, "densidade média de 62 UH (35 UH no lado contralateral)")
        for index in viewer.stubROIs.indices { viewer.stubROIs[index].isSelected = false }
        h.addArea(viewer, 204, 240, 216, 252, mean: 48, selected: true)
        press(h, "g", viewer)
        XCTAssertEqual(h.presenter.copied.last, "densidade média de 48 UH", "na linha média")
        }
    }

    /// O IsiX põe na frente da lista a marca que se clica: cada área guarda o seu papel no nome.
    func testClickingAnAreaDoesNotSwapTheSides() throws {
        try onMain { h in
        let viewer = h.addViewer()
        h.addArea(viewer, 60, 100, 72, 112, mean: 62)
        h.addArea(viewer, 440, 101, 452, 113, mean: 35, selected: true)
        viewer.stubROIs.reverse()   // clicou na primeira antes do G
        for _ in 0..<2 {
            press(h, "g", viewer)
            XCTAssertEqual(h.presenter.copied.last, "densidade média de 62 UH (35 UH no lado contralateral)")
            viewer.stubROIs.reverse()
        }
        // A do outro lado apagada e refeita continua sendo a do outro lado.
        viewer.stubROIs.removeAll { $0.name == "Lado contralateral" }
        h.addArea(viewer, 442, 101, 454, 113, mean: 33, selected: true)
        press(h, "g", viewer)
        XCTAssertEqual(h.presenter.copied.last, "densidade média de 62 UH (33 UH no lado contralateral)")
        }
    }

    /// Duas lesões no corte, cada uma com a sua área do outro lado.
    func testEachAreaIsComparedWithTheOneAcrossFromIt() throws {
        try onMain { h in
        let viewer = h.addViewer()
        h.addArea(viewer, 60, 100, 72, 112, mean: 62)
        h.addArea(viewer, 440, 100, 452, 112, mean: 35, selected: true)
        press(h, "g", viewer)
        for i in viewer.stubROIs.indices { viewer.stubROIs[i].isSelected = false }
        h.addArea(viewer, 80, 180, 92, 192, mean: 50, selected: true)
        press(h, "g", viewer)
        XCTAssertEqual(h.presenter.copied.last, "densidade média de 50 UH")
        viewer.stubROIs[2].isSelected = false
        h.addArea(viewer, 420, 180, 432, 192, mean: 30, selected: true)
        press(h, "g", viewer)
        XCTAssertEqual(h.presenter.copied.last, "densidade média de 50 UH (30 UH no lado contralateral)")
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

    /// Com a cabeça torta, duas áreas perto da linha média, na frente, ficam longe do meio das bordas: vale o eixo de simetria.
    func testOppositeSideInATiltedHead() throws {
        try onMain { h in
        let viewer = h.addViewer(spacing: 0.5), angle = 14.0, turn = angle * .pi / 180
        let samples = HeadAxisTests.head(side: 512, spacing: 0.5, angle: angle, shift: 0, isCT: true)
        viewer.stubSlices = Array(repeating: (viewer.stubGeometry, .float32(try IsiXPixelBuffer(width: 512, height: 512, samples: samples))), count: 40)
        // `a` de lado a lado e `b` da frente para trás, em mm na cabeça.
        @MainActor func area(_ a: Double, _ b: Double, _ mean: Double, selected: Bool = false) {
            let x = 255.5 + (a * cos(turn) - b * sin(turn)) / 0.5, y = 255.5 + (a * sin(turn) + b * cos(turn)) / 0.5
            h.addArea(viewer, x - 5, y - 5, x + 5, y + 5, mean: mean, selected: selected)
        }
        area(14, -62, 58)
        area(-14, -62, 33, selected: true)
        press(h, "g", viewer)
        XCTAssertEqual(h.presenter.copied.last, "densidade média de 58 UH (33 UH no lado contralateral)")
        }
    }

    /// Em um corte com muito fundo, a mediana engana por dez vezes: a unidade é a da série inteira.
    func testUnitOfTheADCComesFromTheWholeSeries() throws {
        try onMain { h in
        let viewer = h.addViewer(modality: "MR", description: "ep2d_diff_ADC")
        let side = viewer.stubGeometry.columns
        @MainActor func slice(_ base: Int) throws -> (IsiXImageGeometry, IsiXPixelData) {
            (viewer.stubGeometry, .float32(try IsiXPixelBuffer(width: side, height: side, samples: (0..<side * side).map { Float(base + $0 % 50) })))
        }
        let (noisy, clean) = (try slice(200), try slice(800))
        let shown = try viewer.series().currentSlice, count = try viewer.series().sliceCount
        viewer.stubSlices = (0..<count).map { $0 == shown ? noisy : clean }
        h.addArea(viewer, 60, 100, 72, 112, mean: 452, selected: true)
        press(h, "g", viewer)
        XCTAssertEqual(h.presenter.copied.last, "ADC médio de 0,45 x 10-3 mm²/s")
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

    /// Uma linha e uma área por medir no mesmo corte: primeiro a última desenhada, que o IsiX deixa selecionada, e no G seguinte a outra.
    func testLineAndAreaOnTheSameSlice() throws {
        try onMain { h in
        let viewer = h.addViewer()
        h.addLine(viewer, 60, 100, 90, 100)
        h.addArea(viewer, 60, 100, 72, 112, mean: 62, selected: true)
        for expected in ["densidade média de 62 UH", "3,0 cm", "densidade média de 62 UH"] {
            press(h, "g", viewer)
            XCTAssertEqual(h.presenter.copied.last, expected)
        }
        // Sem a área selecionada, G refaz a lesão.
        for index in viewer.stubROIs.indices { viewer.stubROIs[index].isSelected = false }
        press(h, "g", viewer)
        XCTAssertEqual(h.presenter.copied.last, "3,0 cm")
        }
        try onMain { h in
        let viewer = h.addViewer()
        h.addArea(viewer, 60, 100, 72, 112, mean: 62)
        h.addLine(viewer, 60, 100, 90, 100)
        for expected in ["3,0 cm", "densidade média de 62 UH", "3,0 cm"] {
            press(h, "g", viewer)
            XCTAssertEqual(h.presenter.copied.last, expected, "a linha por último")
        }
        }
    }

    /// Uma área nova vale mais que a lesão já medida ao lado, mesmo sem estar selecionada.
    func testNewAreaBesideAKnownLesion() throws {
        try onMain { h in
        let viewer = h.addViewer()
        h.addLine(viewer, 60, 100, 90, 100)
        press(h, "g", viewer)
        h.addArea(viewer, 60, 100, 72, 112, mean: 62)
        press(h, "g", viewer)
        XCTAssertEqual(h.presenter.copied.last, "densidade média de 62 UH")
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
        // Com uma linha por medir no mesmo plano, a linha: a área não impede.
        try onMain { h in
        let viewer = h.addViewer()
        h.context.stubMPRWindows = [IsiXMPRWindow(stubSnapshot: IsiXMPRSnapshot(stubSource: viewer.id, planes: [
            IsiXMPRPlane(stubIndex: 0, geometry: viewer.stubGeometry,
                         measurements: [h.mark(viewer.stubGeometry, .oval, "Oval", [(60, 100), (72, 112)], selected: true),
                                        h.mark(viewer.stubGeometry, .line, "Medição", [(60, 100), (90, 100)])]),
        ]))]
        h.desk.isReconstructionInFront = true
        press(h, "g", viewer)
        XCTAssertEqual(h.presenter.copied.last, "3,0 cm")
        }
    }
}
