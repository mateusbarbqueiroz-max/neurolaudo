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
            h.addLine(coronal, 120, 90, 120, 110)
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

    // MARK: G de novo sobre o que já foi medido

    @MainActor private func text(_ h: Harness, _ viewer: IsiXViewer) throws -> String {
        press(h, "f", viewer)
        return try XCTUnwrap(h.presenter.copied.last)
    }

    /// Medir cedo demais, só com o maior diâmetro, e depois desenhar o outro.
    func testTheSecondDiameterDrawnLaterCompletesTheLesion() throws {
        try onMain { h in
        let viewer = h.addViewer()
        h.addLine(viewer, 100, 100, 140, 100)
        press(h, "g", viewer)
        XCTAssertEqual(h.presenter.copied.last, "4,0 cm")
        h.addLine(viewer, 120, 85, 120, 115)
        press(h, "g", viewer)
        XCTAssertEqual(h.presenter.copied.last, "4,0 x 3,0 cm")
        XCTAssertEqual(viewer.stubROIs.map(\.name), ["Lesão 1", "Lesão 1"])
        XCTAssertEqual(try text(h, viewer), "Lesão: medindo 4,0 x 3,0 cm.")
        // Trocar só um dos eixos: apagar e desenhar de novo.
        viewer.stubROIs.removeLast()
        h.addLine(viewer, 122, 82, 122, 117)
        press(h, "g", viewer)
        XCTAssertEqual(try text(h, viewer), "Lesão: medindo 4,0 x 3,5 cm.")
        }
    }

    func testTheHeightDrawnLaterCompletesTheLesion() throws {
        try onMain { h in
        let (axial, coronal) = twoPlanes(h)
        h.addLine(axial, 100, 100, 140, 100)
        h.addLine(axial, 120, 85, 120, 115)
        press(h, "g", axial)
        // No coronal, a altura passa pelo centro da lesão (z de -13 a 12 mm).
        h.addLine(coronal, 122, 88, 122, 113)
        press(h, "g", coronal)
        XCTAssertEqual(h.presenter.copied.last, "4,0 x 3,0 x 2,5 cm")
        XCTAssertTrue(try XCTUnwrap(h.presenter.shown.last).text.contains("Volume estimado"))
        XCTAssertEqual(try text(h, axial), "Lesão: medindo 4,0 x 3,0 x 2,5 cm.")
        // Outra lesão, 9 cm abaixo.
        h.addLine(coronal, 122, 178, 122, 203)
        press(h, "g", coronal)
        XCTAssertEqual(coronal.stubROIs.map(\.name), ["Lesão 1", "Lesão 2"])
        }
    }

    func testAnotherLesionInTheSameSliceIsNotJoined() throws {
        try onMain { h in
        let viewer = h.addViewer()
        h.addLine(viewer, 100, 100, 130, 100)
        press(h, "g", viewer)
        // Perpendicular, mas a 2 cm da primeira.
        h.addLine(viewer, 150, 90, 150, 110)
        press(h, "g", viewer)
        XCTAssertEqual(viewer.stubROIs.map(\.name), ["Lesão 1", "Lesão 2"])
        // Uma linha a mais dentro da que já tem os dois eixos é outra medida (a parte sólida, por exemplo).
        h.addLine(viewer, 115, 90, 115, 112)
        press(h, "g", viewer)
        h.addLine(viewer, 110, 97, 120, 103)
        press(h, "g", viewer)
        XCTAssertEqual(viewer.stubROIs.map(\.name), ["Lesão 1", "Lesão 2", "Lesão 1", "Lesão 3"])
        }
    }

    func testADeletedMeasureGivesItsNumberToTheNewOne() throws {
        try onMain { h in
        let viewer = h.addViewer()
        h.addLine(viewer, 100, 100, 140, 100)
        h.addLine(viewer, 120, 85, 120, 115)
        press(h, "g", viewer)
        viewer.stubROIs = []
        h.addLine(viewer, 102, 101, 138, 101, slice: 20)
        h.addLine(viewer, 121, 86, 121, 114)
        press(h, "g", viewer)
        XCTAssertEqual(h.presenter.copied.last, "3,6 x 2,8 cm")
        XCTAssertTrue(try XCTUnwrap(h.presenter.shown.last).text.contains("No lugar da medida apagada: 4,0 x 3,0 cm"))
        XCTAssertEqual(try text(h, viewer), "Lesão: medindo 3,6 x 2,8 cm.")
        // Apagada só para limpar a imagem, com outra lesão medida em seguida: as duas ficam.
        viewer.stubROIs = []
        h.addLine(viewer, 200, 200, 220, 200)
        press(h, "g", viewer)
        XCTAssertEqual(try text(h, viewer), "Lesão 1: medindo 3,6 x 2,8 cm.\nLesão 2: medindo 2,0 cm.")
        }
    }

    /// A mesma lesão medida em outra sequência, com a primeira série fora da tela: nada foi apagado.
    func testAMeasureOfASeriesThatWasClosedIsKept() throws {
        try onMain { h in
        let flair = h.addViewer(series: "flair"), other = h.addViewer(series: "t1c")
        h.addLine(flair, 100, 100, 150, 100)
        press(h, "g", flair)
        h.context.stubViewers.removeAll { $0.id == flair.id }
        h.addLine(other, 118, 100, 130, 100)
        press(h, "g", other)
        XCTAssertEqual(try text(h, other), "Lesão 1: medindo 5,0 cm.\nLesão 2: medindo 1,2 cm.")
        }
    }

    /// G cedo demais. Só com a linha média, ele espera o ponto do septo; a primeira linha do Evans vira lesão, e a letra da medida
    /// corrige: as linhas mudam de nome e a frase da lesão sai.
    func testAnEarlyGIsCorrectedByTheLetterOfTheMeasure() throws {
        try onMain { h in
        @MainActor func kinds() -> [ReportEntry.Kind] { h.plugin.reports.book(for: "study-1")?.ordered.map(\.kind) ?? [] }
        let viewer = h.addViewer()
        h.addLine(viewer, 100, 20, 100, 180)
        press(h, "g", viewer)
        XCTAssertEqual(kinds(), [])
        h.addPoint(viewer, 106, 100)
        press(h, "g", viewer)
        XCTAssertEqual(kinds(), [.midline])
        viewer.stubROIs = []
        h.addLine(viewer, 60, 60, 105, 60)
        press(h, "g", viewer)
        XCTAssertEqual(Set(kinds()), [.midline, .lesion])
        h.addLine(viewer, 30, 90, 165, 90)
        press(h, "ni", viewer)
        XCTAssertEqual(Set(kinds()), [.midline, .evans])
        XCTAssertEqual(viewer.stubROIs.map(\.name), ["Cornos frontais", "Crânio (interno)"])
        }
    }

    /// A primeira linha virou lesão; com o ponto ao lado, é a medida que pede linha e ponto.
    func testAPointBesideALineAlreadyMeasuredMakesTheOtherMeasure() throws {
        try onMain { h in
        let sagittal = h.addSagittal()
        h.addLine(sagittal, 100, 150, 135, 150)
        press(h, "g", sagittal)
        XCTAssertEqual(h.presenter.copied.last, "3,5 cm")
        h.addPoint(sagittal, 118, 157)
        press(h, "g", sagittal)
        XCTAssertEqual(try text(h, sagittal), "Transição craniocervical: tonsilas cerebelares 7,0 mm abaixo da linha de McRae.")
        }
        try onMain { h in
        let axial = h.addViewer()
        h.addLine(axial, 100, 50, 100, 145)
        press(h, "g", axial)
        h.addPoint(axial, 106, 100)
        press(h, "g", axial)
        XCTAssertEqual(h.plugin.reports.book(for: "study-1")?.ordered.map(\.kind), [.midline])
        }
    }

    /// Um ponto solto no corte de uma lesão pequena não faz dela uma linha média.
    func testALoosePointDoesNotTurnALesionIntoTheMidline() throws {
        try onMain { h in
        let axial = h.addViewer()
        h.addLine(axial, 100, 100, 122, 100)
        press(h, "g", axial)
        h.addPoint(axial, 160, 140)
        press(h, "g", axial)
        XCTAssertEqual(h.presenter.copied.last, "2,2 cm")
        XCTAssertEqual(h.plugin.reports.book(for: "study-1")?.ordered.map(\.kind), [.lesion])
        }
    }

    // MARK: tonsilas

    func testTonsils() throws {
        try onMain { h in
        let viewer = h.addSagittal()
        h.addLine(viewer, 100, 150, 135, 150)
        h.addPoint(viewer, 118, 157)
        press(h, "g", viewer)
        XCTAssertEqual(h.presenter.copied.last, "Transição craniocervical: tonsilas cerebelares 7,0 mm abaixo da linha de McRae.")
        XCTAssertEqual(viewer.stubROIs.map(\.name), ["Linha de McRae", "Tonsila cerebelar"])
        XCTAssertTrue(try XCTUnwrap(h.presenter.shown.last).text.contains("acima de 5 mm, patológico (Aboulezz et al., 1985)"))
        // O ponto corrigido: a frase muda, sem repetir.
        viewer.stubROIs.removeLast()
        h.addPoint(viewer, 118, 147)
        press(h, "g", viewer)
        XCTAssertEqual(try text(h, viewer), "Transição craniocervical: tonsilas cerebelares 3,0 mm acima da linha de McRae.")
        XCTAssertFalse(try XCTUnwrap(h.presenter.shown.last(where: { $0.title.contains("Tonsilas") })).text.contains("patológico"))
        }
    }

    /// Só com a ferramenta de comprimento: a segunda linha vai da ponta da tonsila até a primeira.
    func testTonsilsWithTwoLines() throws {
        try onMain { h in
        let viewer = h.addSagittal()
        h.addLine(viewer, 100, 150, 135, 150)
        h.addLine(viewer, 118, 157, 118, 150.5)
        for _ in 0..<2 {
            press(h, "g", viewer)
            XCTAssertEqual(try text(h, viewer), "Transição craniocervical: tonsilas cerebelares 7,0 mm abaixo da linha de McRae.")
        }
        XCTAssertEqual(viewer.stubROIs.map(\.name), ["Linha de McRae", "Tonsila cerebelar"])
        }
        // G entre uma linha e a outra: a primeira tinha virado lesão.
        try onMain { h in
        let viewer = h.addSagittal()
        h.addLine(viewer, 100, 150, 135, 150)
        press(h, "g", viewer)
        h.addLine(viewer, 118, 157, 118, 150.5)
        press(h, "g", viewer)
        XCTAssertEqual(try text(h, viewer), "Transição craniocervical: tonsilas cerebelares 7,0 mm abaixo da linha de McRae.")
        }
    }

    func testTonsilsInTheMPRAndInTheWindowBeside() throws {
        try onMain { h in
        let sagittal = h.addSagittal(), axial = h.addViewer(series: "3d")
        h.addLine(sagittal, 100, 150, 135, 150)
        h.addPoint(sagittal, 118, 157)
        press(h, "g", axial)
        XCTAssertTrue(try XCTUnwrap(h.presenter.copied.last).contains("7,0 mm abaixo"), "na janela ao lado")
        }
        try onMain { h in
        let sagittal = h.addSagittal()
        h.context.stubViewers = []
        let axial = h.addViewer()
        h.context.stubMPRWindows = [IsiXMPRWindow(stubSnapshot: IsiXMPRSnapshot(stubSource: axial.id, planes: [
            IsiXMPRPlane(stubIndex: 0, geometry: axial.stubGeometry, measurements: []),
            IsiXMPRPlane(stubIndex: 2, geometry: sagittal.stubGeometry, measurements: [
                h.mark(sagittal.stubGeometry, .line, "Length", [(100, 150), (135, 150)]), h.mark(sagittal.stubGeometry, .point, "Point", [(118, 159)]),
            ]),
        ]))]
        h.desk.isReconstructionInFront = true
        for _ in 0..<2 {
            try h.context.stubRun(NeuroLaudoPlugin.Command.measure)
            XCTAssertTrue(try XCTUnwrap(h.presenter.copied.last).contains("9,0 mm abaixo"), "no MPR")
        }
        XCTAssertEqual(h.plugin.reports.book(for: "study-1")?.ordered.map(\.kind), [.tonsils])
        }
    }

    /// Linhas já medidas em separado e selecionadas juntas: valem como novas, e as frases antigas saem.
    func testSelectedLinesAreMeasuredTogether() throws {
        try onMain { h in
        let viewer = h.addViewer()
        h.addLine(viewer, 100, 100, 130, 100)
        press(h, "g", viewer)
        h.addLine(viewer, 135, 90, 135, 110)
        press(h, "g", viewer)
        XCTAssertEqual(viewer.stubROIs.map(\.name), ["Lesão 1", "Lesão 2"])
        h.selectAll(viewer)
        press(h, "g", viewer)
        XCTAssertEqual(viewer.stubROIs.map(\.name), ["Lesão 1", "Lesão 1"])
        XCTAssertEqual(try text(h, viewer), "Lesão: medindo 3,0 x 2,0 cm.")
        // De novo com as mesmas duas: a mesma medida.
        press(h, "g", viewer)
        XCTAssertEqual(try text(h, viewer), "Lesão: medindo 3,0 x 2,0 cm.")
        }
    }
}
