import XCTest
import IsiXPluginKit
@testable import NeuroLaudo

/// O que não pode sair errado sem aviso: número, lado e lesão trocados.
final class MeasureSafetyTests: XCTestCase {
    private func onMain(_ body: @MainActor (Harness) throws -> Void) throws {
        try MainActor.assumeIsolated { try body(try Harness()) }
    }

    @MainActor private func press(_ h: Harness, _ keys: String, _ viewer: IsiXViewer) {
        for key in keys { XCTAssertTrue(h.context.stubPress(String(key), viewer: viewer)) }
    }

    @MainActor private func text(_ h: Harness) -> String { h.presenter.shown.last?.text ?? "" }
    @MainActor private func copied(_ h: Harness) -> String { h.presenter.copied.last ?? "" }
    @MainActor private func kinds(_ h: Harness) -> [ReportEntry.Kind] { h.plugin.reports.book(for: "study-1")?.ordered.map(\.kind) ?? [] }

    // MARK: de que lesão é cada linha

    /// A linha que está ao lado só é o terceiro diâmetro se passa pela lesão.
    func testALineOfAnotherWindowFarFromTheLesionIsNotItsHeight() throws {
        try onMain { h in
            let axial = h.addViewer(), coronal = h.addCoronal()
            h.addLine(axial, 100, 100, 140, 100)
            h.addLine(axial, 120, 85, 120, 115)
            h.addLine(coronal, 300, 90, 300, 110)
            press(h, "g", axial)
            XCTAssertEqual(copied(h), "4,0 x 3,0 cm")
            XCTAssertFalse(text(h).contains("Volume"), text(h))
            XCTAssertTrue(text(h).contains("Não entrou na medida"), text(h))
            XCTAssertEqual(coronal.stubROIs.map(\.name), ["Length"])
        }
    }

    /// Cada plano do MPR guarda selecionada a última linha desenhada nele: isso não é uma escolha.
    func testTheSameInTheMPR() throws {
        for (isFar, isLastSelected) in [(true, false), (false, false), (true, true), (false, true)] {
            try onMain { h in
                let coronal = h.addCoronal()
                h.context.stubViewers = []
                let axial = h.addViewer(), column = isFar ? 300.0 : 122.0
                h.context.stubMPRWindows = [IsiXMPRWindow(stubSnapshot: IsiXMPRSnapshot(stubSource: axial.id, planes: [
                    IsiXMPRPlane(stubIndex: 0, geometry: axial.stubGeometry, measurements: [
                        h.mark(axial.stubGeometry, .line, "Length", [(120, 85), (120, 115)], selected: isLastSelected),
                        h.mark(axial.stubGeometry, .line, "Length", [(100, 100), (140, 100)]),
                    ]),
                    IsiXMPRPlane(stubIndex: 1, geometry: coronal.stubGeometry, measurements: [
                        h.mark(coronal.stubGeometry, .line, "Length", [(column, 90), (column, 110)], selected: isLastSelected),
                    ]),
                ]))]
                h.desk.isReconstructionInFront = true
                try h.context.stubRun(NeuroLaudoPlugin.Command.measure)
                XCTAssertEqual(copied(h), isFar ? "4,0 x 3,0 cm" : "4,0 x 3,0 x 2,0 cm")
                XCTAssertEqual(text(h).contains("Não entrou na medida"), isFar, text(h))
            }
        }
    }

    /// Uma lesão alta, medida no axial perto de uma das pontas.
    func testATallLesionMeasuredNearItsTop() throws {
        try onMain { h in
            let axial = h.addViewer(), coronal = h.addCoronal()
            h.addLine(axial, 100, 100, 120, 100)
            h.addLine(axial, 110, 91, 110, 109)
            h.addLine(coronal, 112, 95, 112, 155)
            press(h, "g", axial)
            XCTAssertEqual(copied(h), "2,0 x 1,8 x 6,0 cm")
        }
    }

    func testTwoLesionsInTheSameSliceAreMeasuredOneAtATime() throws {
        try onMain { h in
            let viewer = h.addViewer()
            h.addLine(viewer, 100, 100, 123, 100)
            h.addLine(viewer, 180, 91, 180, 109, selected: true)
            press(h, "g", viewer)
            XCTAssertEqual(copied(h), "1,8 cm", "a última desenhada")
            XCTAssertTrue(text(h).contains("G de novo"), text(h))
            press(h, "g", viewer)
            XCTAssertEqual(copied(h), "2,3 cm")
            XCTAssertFalse(text(h).contains("G de novo"), text(h))
            press(h, "f", viewer)
            XCTAssertEqual(copied(h), "Lesão 1: medindo 1,8 cm.\nLesão 2: medindo 2,3 cm.")
        }
    }

    func testTwoDiametersAndALineOfAnotherLesion() throws {
        try onMain { h in
            let viewer = h.addViewer()
            h.addLine(viewer, 100, 100, 140, 100)
            h.addLine(viewer, 120, 85, 120, 115)
            h.addLine(viewer, 200, 200, 212, 200)
            press(h, "gg", viewer)
            XCTAssertEqual(viewer.stubROIs.map(\.name), ["Lesão 2", "Lesão 2", "Lesão 1"], "a última desenhada é medida primeiro")
            press(h, "f", viewer)
            XCTAssertEqual(copied(h), "Lesão 1: medindo 1,2 cm.\nLesão 2: medindo 4,0 x 3,0 cm.")
        }
    }

    /// Três linhas que se cruzam no mesmo corte não têm uma altura: quem mede escolhe duas.
    func testThreeCrossingLinesOfTheSameSliceAreNotAVolume() throws {
        try onMain { h in
            let viewer = h.addViewer()
            h.addLine(viewer, 100, 100, 140, 100)
            h.addLine(viewer, 120, 85, 120, 115)
            h.addLine(viewer, 108, 88, 132, 112)
            XCTAssertTrue(try h.problem(NeuroLaudoPlugin.Command.measure, viewer: viewer).contains("elecione"))
            XCTAssertEqual(kinds(h), [])
        }
    }

    /// Duas lesões que ganharam o mesmo número em dias diferentes: G refaz só a que está na frente.
    func testTwoLesionsWithTheSameNumberAreNotJoined() throws {
        try onMain { h in
            let flair = h.addViewer(series: "flair"), coronal = h.addCoronal()
            h.addLine(flair, 100, 100, 130, 100)
            h.addLine(coronal, 300, 60, 300, 80)
            for viewer in [flair, coronal] { viewer.stubROIs[0].name = "Lesão 1" }
            press(h, "g", flair)
            XCTAssertEqual(copied(h), "3,0 cm")
        }
    }

    // MARK: que medida é

    func testALoosePointBesideALesionBeforeTheFirstG() throws {
        try onMain { h in
            let viewer = h.addViewer()
            h.addLine(viewer, 100, 100, 122, 100)
            h.addPoint(viewer, 160, 140)
            press(h, "g", viewer)
            XCTAssertEqual(copied(h), "2,2 cm")
            XCTAssertEqual(kinds(h), [.lesion])
        }
    }

    func testTheMidlineAlsoInTheCoronal() throws {
        try onMain { h in
            let viewer = h.addCoronal()
            h.addLine(viewer, 100, 40, 100, 160)
            h.addLine(viewer, 100, 90, 108, 90)
            press(h, "g", viewer)
            XCTAssertEqual(kinds(h), [.midline])
            XCTAssertTrue(text(h).contains("8,0 mm para a esquerda"), text(h))
        }
    }

    /// Uma coleção junto da tábua óssea: uma linha longa de frente para trás e a espessura.
    func testASubduralCollectionIsNotTheMidline() throws {
        try onMain { h in
            let viewer = h.addViewer()
            h.addLine(viewer, 45, 50, 45, 160)
            h.addLine(viewer, 40, 100, 52, 100)
            press(h, "g", viewer)
            XCTAssertEqual(kinds(h), [.lesion])
            XCTAssertEqual(copied(h), "11,0 x 1,2 cm")
        }
    }

    /// A largura dos caudados com a do crânio não é o índice de Evans.
    func testTheBicaudateWidthIsNotEvans() throws {
        try onMain { h in
            let viewer = h.addViewer()
            h.addLine(viewer, 93, 100, 107, 100)
            h.addLine(viewer, 35, 105, 165, 105)
            press(h, "g", viewer)
            XCTAssertFalse(kinds(h).contains(.evans))
        }
    }

    /// Um meningioma medido em "T", da base para cima.
    func testALesionInTheShapeOfATIsNotTheTonsils() throws {
        try onMain { h in
            let viewer = h.addSagittal()
            h.addLine(viewer, 100, 150, 135, 150)
            h.addLine(viewer, 118, 150, 118, 130)
            press(h, "g", viewer)
            XCTAssertEqual(kinds(h), [.lesion])
            XCTAssertEqual(copied(h), "3,5 x 2,0 cm")
        }
    }

    // MARK: hematoma

    /// A altura saiu da tela, e no lugar dela aparece a linha de uma lesão.
    func testTheHematomaKeepsItsOwnLines() throws {
        try onMain { h in
            let axial = h.addViewer(), coronal = h.addCoronal()
            h.addLine(axial, 100, 100, 140, 100)
            h.addLine(axial, 120, 85, 120, 115)
            h.addLine(coronal, 120, 90, 120, 110)
            press(h, "nh", axial)
            let first = text(h)
            h.addLine(coronal, 200, 50, 205, 50, slice: 10)
            coronal.stubROIs[1].name = "Lesão 1"
            coronal.stubSeries.currentSlice = 10
            press(h, "nh", axial)
            XCTAssertEqual(text(h), first)
            XCTAssertEqual(coronal.stubROIs.map(\.name), ["Hematoma C", "Lesão 1"])
        }
    }

    /// Dois eixos de outro hematoma, e a altura do primeiro ainda na tela.
    func testANewHematomaDoesNotTakeTheHeightOfTheOldOne() throws {
        try onMain { h in
            let axial = h.addViewer(), coronal = h.addCoronal()
            h.addLine(axial, 100, 100, 140, 100)
            h.addLine(axial, 120, 85, 120, 115)
            h.addLine(coronal, 120, 90, 120, 110)
            press(h, "nh", axial)
            axial.stubSeries.currentSlice = 30
            h.addLine(axial, 200, 200, 230, 200, slice: 30)
            h.addLine(axial, 215, 190, 215, 210, slice: 30)
            _ = try h.problem(NeuroLaudoPlugin.Command.hematoma, viewer: axial)
            XCTAssertEqual(coronal.stubROIs.map(\.name), ["Hematoma C"])
        }
    }

    /// Três janelas, cada uma com a sua última linha selecionada: valem as três que passam umas pelas outras.
    func testTheHematomaIsNotTheLastLineOfEachWindow() throws {
        for isLastSelected in [true, false] {
            try onMain { h in
                let axial = h.addViewer(), coronal = h.addCoronal(), other = h.addViewer(series: "flair")
                h.addLine(axial, 100, 100, 140, 100)
                h.addLine(axial, 120, 85, 120, 115, selected: isLastSelected)
                h.addLine(coronal, 120, 90, 120, 110, selected: isLastSelected)
                h.addLine(other, 200, 200, 212, 200, selected: isLastSelected)
                press(h, "nh", axial)
                XCTAssertTrue(text(h).contains("4,0 x 3,0 x 2,0 cm"), text(h))
                XCTAssertTrue(text(h).contains("Não entrou na medida: uma linha"), text(h))
                XCTAssertFalse(copied(h).contains("Não entrou"), copied(h))
                XCTAssertEqual(other.stubROIs.map(\.name), ["Length"])
            }
        }
    }

    /// Duas alturas, no coronal e no sagital: quem mede escolhe.
    func testTheHematomaWithTwoHeightsAsksWhichOne() throws {
        try onMain { h in
            let axial = h.addViewer(), coronal = h.addCoronal()
            h.addLine(axial, 100, 100, 140, 100)
            h.addLine(axial, 120, 85, 120, 115)
            h.addLine(coronal, 120, 90, 120, 110)
            h.addLine(coronal, 124, 88, 124, 112)
            XCTAssertTrue(try h.problem(NeuroLaudoPlugin.Command.hematoma, viewer: axial).contains("4"))
            XCTAssertEqual(kinds(h), [])
        }
    }

    func testTheHematomaSaysWhenALineIsFarFromTheOthers() throws {
        try onMain { h in
            let axial = h.addViewer(), coronal = h.addCoronal()
            h.addLine(axial, 100, 100, 140, 100)
            h.addLine(axial, 120, 85, 120, 115)
            h.addLine(coronal, 300, 90, 300, 110)
            press(h, "nh", axial)
            XCTAssertTrue(text(h).contains("4,0 x 3,0 x 2,0 cm"), text(h))
            XCTAssertTrue(text(h).contains("longe das outras"), text(h))
            XCTAssertFalse(copied(h).contains("longe"), "o aviso não vai para o laudo")
        }
    }

    /// O texto do exame guarda um hematoma só: quem mede dois precisa saber.
    func testASecondHematomaSaysThatItTookThePlaceOfTheFirst() throws {
        try onMain { h in
            let axial = h.addViewer(), coronal = h.addCoronal()
            @MainActor func draw(_ x: Double, selected: Bool) {
                h.addLine(axial, x - 20, 100, x + 20, 100, selected: selected)
                h.addLine(axial, x, 85, x, 115, selected: selected)
                h.addLine(coronal, x, 90, x, 110, selected: selected)
            }
            draw(120, selected: false)
            press(h, "nh", axial)
            press(h, "nh", axial)
            XCTAssertFalse(text(h).contains("no lugar"), "refazer o mesmo não é outro: " + text(h))
            draw(220, selected: true)
            press(h, "nh", axial)
            XCTAssertTrue(text(h).contains("entrou no lugar do outro"), text(h))
        }
    }

    // MARK: estenose da carótida

    /// A menor luz e a carótida distal, com `x` no lado do paciente (positivo: esquerda).
    @MainActor private func drawCarotid(_ h: Harness, _ viewer: IsiXViewer, x: Double, lumen: Double, selected: Bool = false) {
        h.addLine(viewer, 100 + x, 100, 100 + x + lumen, 100, slice: 12, selected: selected)
        h.addLine(viewer, 100 + x, 100, 100 + x + 6, 100, slice: 35, selected: selected)
    }

    func testTheCarotidWithoutASideDoesNotEraseTheRightOne() throws {
        try onMain { h in
            let viewer = h.addViewer()
            drawCarotid(h, viewer, x: -30, lumen: 2.4)
            press(h, "ns", viewer)
            drawCarotid(h, viewer, x: 0, lumen: 1.5)
            press(h, "ns", viewer)
            press(h, "f", viewer)
            XCTAssertTrue(copied(h).contains("direita: estenose entre 50-69%"), copied(h))
            XCTAssertTrue(copied(h).contains("___: estenose"), copied(h))
        }
    }

    func testEachCarotidIsMeasuredWithItsOwnLines() throws {
        try onMain { h in
            let viewer = h.addViewer()
            drawCarotid(h, viewer, x: -30, lumen: 2.4)
            press(h, "ns", viewer)
            // Só uma linha do outro lado: falta a outra, e o valor antigo não é repetido.
            h.addLine(viewer, 130, 100, 134.5, 100, slice: 12)
            XCTAssertTrue(try h.problem(NeuroLaudoPlugin.Command.stenosis, viewer: viewer).contains("falta"))
            h.addLine(viewer, 130, 100, 136, 100, slice: 35)
            press(h, "ns", viewer)
            XCTAssertTrue(copied(h).contains("esquerda"), copied(h))
            // As duas medidas: G refaz a da marca selecionada.
            for (index, side) in [(0, "direita"), (2, "esquerda")] {
                viewer.stubSeries.currentSlice = 12
                for mark in viewer.stubROIs.indices { viewer.stubROIs[mark].isSelected = mark == index }
                press(h, "g", viewer)
                XCTAssertTrue(copied(h).contains(side), "\(side): \(copied(h)) \(text(h))")
            }
            // Uma das duas linhas refeita.
            for mark in viewer.stubROIs.indices { viewer.stubROIs[mark].isSelected = false }
            viewer.stubROIs.removeFirst()
            h.addLine(viewer, 70, 100, 71.5, 100, slice: 12)
            press(h, "ns", viewer)
            XCTAssertTrue(copied(h).contains("direita: estenose acima de 70%") || text(h).contains("NASCET 75%"), copied(h) + text(h))
        }
    }

    func testTheTwoLinesAreOfTheSameCarotid() throws {
        try onMain { h in
            let viewer = h.addViewer()
            h.addLine(viewer, 70, 100, 72.4, 100, slice: 12)
            h.addLine(viewer, 130, 100, 136, 100, slice: 35)
            XCTAssertTrue(try h.problem(NeuroLaudoPlugin.Command.stenosis, viewer: viewer).contains("lados diferentes"))
        }
    }

    /// Uma tentativa esquecida no mesmo corte: valem as duas selecionadas, e o aviso diz que sobrou uma.
    func testTheStenosisSaysThatALineWasLeftOut() throws {
        try onMain { h in
            let viewer = h.addViewer()
            h.addLine(viewer, 70, 100, 80, 100, slice: 12)
            h.addLine(viewer, 70, 100, 72.4, 100, slice: 12, selected: true)
            h.addLine(viewer, 70, 100, 76, 100, slice: 35, selected: true)
            press(h, "ns", viewer)
            XCTAssertTrue(text(h).contains("60%"), text(h))
            XCTAssertTrue(text(h).contains("Não entrou na medida: uma linha"), text(h))
            XCTAssertFalse(copied(h).contains("Não entrou"), copied(h))
        }
    }

    /// Dois avisos na mesma medida, sem repetir o resultado.
    func testTheWarningsOfTheStenosisDoNotRepeatIt() throws {
        try onMain { h in
            let viewer = h.addCoronal()
            h.addLine(viewer, 130, 100, 131, 100)
            h.addLine(viewer, 130, 130, 133, 130)
            press(h, "ns", viewer)
            let lines = text(h).components(separatedBy: "\n")
            XCTAssertEqual(Set(lines).count, lines.count, text(h))
            XCTAssertTrue(text(h).contains("suboclusão"), text(h))
            XCTAssertTrue(text(h).contains("abaixo"), text(h))
        }
    }

    func testTheDistalCarotidIsAboveTheStenosis() throws {
        for isAbove in [true, false] {
            try onMain { h in
                let viewer = h.addCoronal()
                h.addLine(viewer, 130, 100, 132.4, 100)
                h.addLine(viewer, 130, isAbove ? 60 : 130, 136, isAbove ? 60 : 130)
                press(h, "ns", viewer)
                XCTAssertTrue(copied(h).contains("50-69%"), copied(h))
                XCTAssertEqual(text(h).contains("abaixo"), !isAbove, text(h))
            }
        }
    }

    // MARK: ASPECTS

    /// Quem esquece de escolher o lado não leva "direita" para o laudo.
    func testAspectsWithoutASideHasABlank() throws {
        let choice = AspectsChoice(affected: ["M2"], side: nil)
        for style in ClinicStyle.allCases {
            XCTAssertEqual(choice.sentence(for: style), "ASPECTS: 9 (território da artéria cerebral média ___; acometimento de: M2).")
        }
        XCTAssertTrue(choice.sentence.contains("média ___"))
        XCTAssertTrue(AspectsChoice(affected: [], side: .left).sentence(for: .sabin).contains("média esquerda"))
    }

    // MARK: ângulos, índices e áreas

    /// Uma curva de 110° não é de 70°.
    func testACurveOfMoreThanNinetyDegrees() throws {
        try onMain { h in
            let viewer = h.addCoronal()
            // Linhas a 55° da horizontal, uma para cada lado, desenhadas em sentidos opostos.
            h.addCobb(viewer, [(100, 60), (122.94, 92.77), (122.94, 140), (100, 172.77)])
            press(h, "g", viewer)
            XCTAssertEqual(copied(h), "110°")
        }
        for (first, second, expected) in [(55.0, -55.0, 110.0), (10, -20, 30), (35, 10, 25), (80, -5, 85)] {
            func line(_ tilt: Double, _ z: Double, reversed: Bool) -> Segment {
                let a = Vec3(x: 0, y: 0, z: z), b = Vec3(x: 30 * cos(tilt * .pi / 180), y: 0, z: z + 30 * sin(tilt * .pi / 180))
                return reversed ? Segment(start: b, end: a) : Segment(start: a, end: b)
            }
            for reversed in [true, false] {
                XCTAssertEqual(try XCTUnwrap(Geometry.cobbAngle(line(first, 50, reversed: reversed), line(second, -50, reversed: false))), expected,
                               accuracy: 0.01)
            }
        }
    }

    func testEvansDecidesByTheNumberShown() {
        XCTAssertFalse(EvansResult(hornsMM: 36.36, skullMM: 120).isEnlarged, "0,303 aparece como 0,30")
        XCTAssertTrue(EvansResult(hornsMM: 36.72, skullMM: 120).isEnlarged)
        XCTAssertFalse(EvansResult(hornsMM: 36, skullMM: 120).isEnlarged)
    }

    /// Uma área sem pixels (um clique sem arrastar, ou fora da imagem) não tem média.
    func testAnAreaWithoutPixelsHasNoDensity() throws {
        for (mean, deviation) in [(0.0, 0.0), (.nan, .nan), (.infinity, 0)] {
            try onMain { h in
                let viewer = h.addViewer()
                h.addArea(viewer, 100, 100, 101, 101, mean: mean, deviation: deviation)
                _ = try h.problem(NeuroLaudoPlugin.Command.measure, viewer: viewer)
            }
        }
    }
}
