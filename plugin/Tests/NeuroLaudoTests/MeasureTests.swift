import XCTest
import IsiXPluginKit
@testable import NeuroLaudo

/// G: uma tecla para todas as medidas, com as linhas em qualquer janela do exame.
final class MeasureTests: XCTestCase {
    private func onMain(_ body: @MainActor (Harness) throws -> Void) throws {
        try MainActor.assumeIsolated { try body(try Harness()) }
    }

    @MainActor private func press(_ h: Harness, _ keys: String, _ viewer: IsiXViewer) {
        for key in keys { XCTAssertTrue(h.context.stubPress(String(key), viewer: viewer)) }
    }

    /// Um axial e um coronal do mesmo exame.
    @MainActor private func twoPlanes(_ h: Harness) -> (axial: IsiXViewer, coronal: IsiXViewer) {
        let axial = h.addViewer()
        let coronal = h.addCoronal()
        return (axial, coronal)
    }

    func testOneAndTwoDiameters() throws {
        try onMain { h in
        let viewer = h.addViewer()
        h.addLine(viewer, 100, 100, 118, 100)
        press(h, "g", viewer)
        let one = try XCTUnwrap(h.presenter.copied.last)
        h.addLine(viewer, 200, 200, 223, 200)
        h.addLine(viewer, 211, 190, 211, 208)
        press(h, "g", viewer)
        let two = try XCTUnwrap(h.presenter.copied.last)
        XCTAssertEqual(one.components(separatedBy: " x ").count, 1, one)
        XCTAssertEqual(two.components(separatedBy: " x ").count, 2, two)
        XCTAssertEqual(viewer.stubROIs.map(\.name), ["Lesão 1", "Lesão 2", "Lesão 2"])
        press(h, "f", viewer)
        XCTAssertEqual(h.presenter.copied.last, "Lesão 1: medindo \(one).\nLesão 2: medindo \(two).")
        }
    }

    /// Dois eixos no axial e o terceiro no coronal, com qualquer das duas janelas ativa.
    func testThreeDiametersFromEitherWindow() throws {
        for frontIsAxial in [true, false] {
            try onMain { h in
            let (axial, coronal) = twoPlanes(h)
            h.addLine(axial, 100, 100, 140, 100)
            h.addLine(axial, 120, 85, 120, 115)
            h.addLine(coronal, 120, 100, 120, 120)
            press(h, "g", frontIsAxial ? axial : coronal)
            let text = try XCTUnwrap(h.presenter.copied.last)
            let sizes = text.replacingOccurrences(of: " cm", with: "").replacingOccurrences(of: ",", with: ".")
                .components(separatedBy: " x ").compactMap(Double.init)
            XCTAssertEqual(sizes.count, 3, text)
            XCTAssertGreaterThan(sizes[0], sizes[1], "os dois do mesmo corte vêm primeiro")
            XCTAssertTrue(try XCTUnwrap(h.presenter.shown.last).text.contains("Volume estimado"))
            XCTAssertEqual(Set((axial.stubROIs + coronal.stubROIs).map(\.name)), ["Lesão 1"])
            // Era hematoma: N H refaz com as mesmas três linhas.
            press(h, "nh", frontIsAxial ? axial : coronal)
            XCTAssertTrue(try XCTUnwrap(h.presenter.copied.last).hasPrefix("Hematoma: medindo "), h.presenter.copied.last ?? "")
            XCTAssertEqual(h.plugin.reports.book(for: "study-1")?.ordered.map(\.kind), [.hematoma], "a frase da lesão não fica repetida")
            }
        }
    }

    func testKnownMeasuresAreRecognised() throws {
        try onMain { h in
        let midline = h.addViewer()
        h.addLine(midline, 128, 40, 128, 220)
        h.addPoint(midline, 136, 128)
        press(h, "g", midline)
        XCTAssertTrue(try XCTUnwrap(h.presenter.copied.last).hasPrefix("Estruturas da linha média: desvio de"))
        let evans = h.addViewer(series: "evans")
        h.addLine(evans, 40, 200, 160, 200)
        h.addLine(evans, 80, 180, 122, 180)
        press(h, "g", evans)
        XCTAssertTrue(try XCTUnwrap(h.presenter.copied.last).contains("índice de Evans"))
        }
    }

    func testChoosingLinesAndNothingDrawn() throws {
        try onMain { h in
        let viewer = h.addViewer()
        press(h, "g", viewer)
        XCTAssertEqual(h.presenter.shown.last?.style, .problem)
        XCTAssertTrue(try XCTUnwrap(h.presenter.shown.last).text.contains("tecla L"))
        // Quatro linhas não são uma medida; duas selecionadas são a escolha do usuário.
        h.addLine(viewer, 20, 20, 60, 20)
        h.addLine(viewer, 20, 60, 60, 60)
        h.addLine(viewer, 100, 100, 123, 100, selected: true)
        h.addLine(viewer, 111, 90, 111, 108, selected: true)
        press(h, "g", viewer)
        XCTAssertEqual(h.presenter.copied.last?.components(separatedBy: " x ").count, 2)
        XCTAssertEqual(viewer.stubROIs.filter { $0.name == "Lesão 1" }.count, 2)
        }
    }

    func testStenosisFromTwoSlices() throws {
        try onMain { h in
        let viewer = h.addViewer()
        h.addLine(viewer, 100, 100, 102.4, 100, slice: 12)
        h.addLine(viewer, 100, 100, 106, 100, slice: 35)
        press(h, "ns", viewer)
        let text = try XCTUnwrap(h.presenter.copied.last)
        XCTAssertTrue(text.contains("50-69%"), text)
        XCTAssertTrue(try XCTUnwrap(h.presenter.shown.last).text.contains("NASCET 60%"))
        XCTAssertEqual(viewer.stubROIs.map(\.name), MeasureCommand.nascetNames)
        }
    }
}
