import Foundation
import XCTest
import IsiXPluginKit
@testable import NeuroLaudo

/// O cálculo: ângulo caloso e ângulo de Cobb.
final class AngleRulesTests: XCTestCase {
    /// Uma linha no coronal, em milímetros: x para a esquerda do paciente, z para cima.
    private func coronal(_ x0: Double, _ z0: Double, _ x1: Double, _ z1: Double) -> Segment {
        Segment(start: Vec3(x: x0, y: 0, z: z0), end: Vec3(x: x1, y: 0, z: z1))
    }
    /// Uma linha de `length` centrada em (x, z), inclinada `tilt` graus em relação à horizontal.
    private func plate(_ x: Double, _ z: Double, tilt: Double, length: Double) -> Segment {
        let a = tilt * .pi / 180, dx = cos(a) * length / 2, dz = sin(a) * length / 2
        return coronal(x - dx, z - dz, x + dx, z + dz)
    }

    func testOpeningGoesFromZeroTo180Degrees() throws {
        // Dois lados de triângulos 3-4-5 que saem do vértice: 73,74° e, deitados, 106,26°.
        let narrow = try XCTUnwrap(Geometry.opening(coronal(0, 0, -30, 40), coronal(0, 0, 30, 40)))
        let wide = try XCTUnwrap(Geometry.opening(coronal(0, 0, -40, 30), coronal(0, 0, 40, 30)))
        XCTAssertEqual(narrow, 73.74, accuracy: 0.01)
        XCTAssertEqual(wide, 106.26, accuracy: 0.01)
        XCTAssertNil(Geometry.opening(coronal(0, 0, 0, 0), coronal(0, 0, 30, 40)))
    }

    /// Duas linhas sobre o teto dos ventrículos, que não chegam a se tocar e foram desenhadas em qualquer sentido.
    func testOpeningOfTwoSeparateLinesKeepsTheObtuseAngle() throws {
        let left = coronal(-8, 6, -40, 30), right = coronal(8, 6, 40, 30)
        for first in [left, Segment(start: left.end, end: left.start)] {
            for second in [right, Segment(start: right.end, end: right.start)] {
                XCTAssertEqual(try XCTUnwrap(Geometry.opening(first, second)), 106.26, accuracy: 0.01)
            }
        }
        XCTAssertEqual(try XCTUnwrap(Geometry.opening(coronal(0, 0, 40, 0), coronal(0, 30, 40, 30))), 0, accuracy: 0.01, "paralelas")
    }

    /// O número mostrado é o que decide: nunca "90°, abaixo de 90°".
    func testTheShownNumberDecidesIfTheCallosalAngleIsNarrow() {
        XCTAssertEqual(CallosalAngleResult(angleDegrees: 89.6).value, "90°")
        XCTAssertFalse(CallosalAngleResult(angleDegrees: 89.6).isNarrow)
        XCTAssertEqual(CallosalAngleResult(angleDegrees: 89.4).value, "89°")
        XCTAssertTrue(CallosalAngleResult(angleDegrees: 89.4).isNarrow)
    }

    /// Coronal perpendicular ao hipocampo não é o do ângulo caloso.
    func testATiltedCoronalIsPointedOut() {
        XCTAssertNil(CallosalAngleResult(angleDegrees: 72, tiltDegrees: 12).warning)
        XCTAssertTrue(CallosalAngleResult(angleDegrees: 72, tiltDegrees: 28).warning?.contains("28°") ?? false)
    }

    func testSentencesInBothFormats() {
        XCTAssertEqual(ClinicPhrases.callosalAngle(CallosalAngleResult(angleDegrees: 72.4)),
                       [.sabin: "Ângulo caloso de 72° (reduzido, abaixo de 90°).",
                        .dfStar: "Sistema ventricular: ângulo caloso de 72° (reduzido, abaixo de 90°)."])
        XCTAssertEqual(ClinicPhrases.callosalAngle(CallosalAngleResult(angleDegrees: 104))[.sabin], "Ângulo caloso de 104° (não reduzido).")
        XCTAssertEqual(ClinicPhrases.cobb("32°"), [.sabin: "Ângulo de Cobb de 32°.", .dfStar: "Alinhamento: ângulo de Cobb de 32°."])
        XCTAssertEqual(ClinicPhrases.cobb("18°", number: 2),
                       [.sabin: "Curvatura 2: ângulo de Cobb de 18°.", .dfStar: "Alinhamento, curvatura 2: ângulo de Cobb de 18°."])
    }

    /// Uma linha em cada platô, no coronal ou no sagital da coluna.
    func testTwoEndplatesInTheSpineAreCobb() {
        let thoracic = [plate(0, 60, tilt: 18, length: 32), plate(5, -60, tilt: -14, length: 36)]
        XCTAssertEqual(MeasureGuess.of(thoracic, points: 0, plane: .coronal, isSpine: true), .cobb)
        XCTAssertEqual(MeasureGuess.of(thoracic, points: 0, plane: .sagittal, isSpine: true), .cobb)
        // Linhas longas, que atravessam a imagem: não são o índice de Evans.
        let long = [plate(0, 60, tilt: 10, length: 120), plate(0, -60, tilt: -8, length: 70)]
        XCTAssertEqual(MeasureGuess.of(long, points: 0, plane: .coronal, isSpine: true), .cobb)
        // Prolongadas até se cruzarem do lado da coluna.
        let crossing = [plate(0, 20, tilt: 20, length: 140), plate(0, -20, tilt: -20, length: 140)]
        XCTAssertEqual(MeasureGuess.of(crossing, points: 0, plane: .coronal, isSpine: true), .cobb)
        // Um acunhamento: platôs da mesma vértebra.
        XCTAssertEqual(MeasureGuess.of([plate(0, 10, tilt: 8, length: 34), plate(0, -10, tilt: -9, length: 36)], points: 0,
                                       plane: .sagittal, isSpine: true), .cobb)
    }

    func testOtherPairsOfLinesInTheSpineAreStillALesion() {
        let guess = { (lines: [Segment], plane: ImagePlane) in MeasureGuess.of(lines, points: 0, plane: plane, isSpine: true) }
        XCTAssertEqual(guess([plate(0, 0, tilt: 0, length: 22), plate(0, 0, tilt: 90, length: 18)], .sagittal), .lesion, "dois diâmetros")
        XCTAssertEqual(guess([plate(0, 0, tilt: 45, length: 26), plate(0, 0, tilt: -45, length: 20)], .coronal), .lesion, "lesão oblíqua")
        XCTAssertEqual(guess([plate(0, 40, tilt: 3, length: 11), plate(0, -10, tilt: 0, length: 9)], .sagittal), .lesion, "canal em dois níveis")
        XCTAssertEqual(guess([plate(0, 0, tilt: 88, length: 24), plate(30, 0, tilt: 92, length: 18)], .sagittal), .lesion, "altura do corpo")
        XCTAssertEqual(guess([plate(0, 60, tilt: 18, length: 32), plate(5, -60, tilt: -14, length: 36)], .axial), .lesion, "no axial")
    }

    func testTheSameLinesInTheHeadAreNotCobb() {
        let lines = [plate(0, 60, tilt: 18, length: 32), plate(5, -60, tilt: -14, length: 36)]
        XCTAssertEqual(MeasureGuess.of(lines, points: 0, plane: .coronal), .lesion)
    }

    func testWhatAnAngleIs() {
        let guess = { (isTwoLines: Bool, degrees: Double, plane: ImagePlane?, regions: [StudyRegion]) in
            AngleGuess.of(isTwoLines: isTwoLines, degrees: degrees, plane: plane, regions: regions)
        }
        XCTAssertEqual(guess(false, 72, .coronal, [.brain]), .callosal)
        XCTAssertEqual(guess(true, 110, .coronal, [.brain]), .callosal, "a ferramenta de Cobb no coronal do encéfalo")
        XCTAssertEqual(guess(false, 72, .axial, [.brain]), .other)
        XCTAssertEqual(guess(true, 40, .sagittal, [.brain]), .other)
        XCTAssertEqual(guess(true, 32, .coronal, [.spine]), .cobb)
        XCTAssertEqual(guess(true, 32, .sagittal, [.spine]), .cobb)
        XCTAssertEqual(guess(false, 32, .coronal, [.spine]), .cobb)
        XCTAssertEqual(guess(false, 150, .coronal, [.spine]), .other)
        XCTAssertEqual(guess(false, 32, .sagittal, [.spine]), .other, "clivo-axial, lombossacro…")
        XCTAssertEqual(guess(false, 72, .coronal, []), .other)
        XCTAssertEqual(guess(true, 32, nil, []), .cobb, "a ferramenta diz o que é")
        // Encéfalo e coluna no mesmo exame: a ferramenta decide.
        XCTAssertEqual(guess(false, 72, .coronal, [.brain, .spine]), .callosal)
        XCTAssertEqual(guess(true, 32, .coronal, [.brain, .spine]), .cobb)
    }
}

/// G com as ferramentas de ângulo do IsiX, em qualquer janela do exame.
final class AngleTests: XCTestCase {
    /// 73,74° e 106,26°, com o vértice embaixo.
    private let narrow = [(110.0, 60.0), (140.0, 100.0), (170.0, 60.0)]
    private let wide = [(100.0, 70.0), (140.0, 100.0), (180.0, 70.0)]
    /// Duas linhas que fazem 32° (16° para cada lado), uma 80 mm abaixo da outra.
    private let curve = [(100.0, 100.0), (138.45, 111.03), (100.0, 191.03), (138.45, 180.0)]

    private func onMain(_ body: @MainActor (Harness) throws -> Void) throws {
        try MainActor.assumeIsolated { try body(try Harness()) }
    }

    @MainActor private func press(_ h: Harness, _ keys: String, _ viewer: IsiXViewer) {
        for key in keys { XCTAssertTrue(h.context.stubPress(String(key), viewer: viewer)) }
    }

    @MainActor private func spine(_ h: Harness, series: String = "col") -> IsiXViewer {
        let viewer = h.addCoronal(series: series)
        viewer.stubSeries.seriesDescription = "COLUNA COR T2"
        viewer.stubSeries.modality = "MR"
        return viewer
    }

    /// Um MPR de `source` com estas marcas no axial e no coronal.
    @MainActor private func openMPR(_ h: Harness, _ source: IsiXViewer, axial: [IsiXROI] = [], coronal: [IsiXROI], like: IsiXViewer) {
        h.context.stubMPRWindows = [IsiXMPRWindow(stubSnapshot: IsiXMPRSnapshot(stubSource: source.id, planes: [
            IsiXMPRPlane(stubIndex: 0, geometry: source.stubGeometry, measurements: axial),
            IsiXMPRPlane(stubIndex: 1, geometry: like.stubGeometry, measurements: coronal),
        ]))]
    }

    func testCallosalAngleOnTheImageInFront() throws {
        try onMain { h in
        let coronal = h.addCoronal()
        coronal.stubSeries.seriesDescription = "CRANIO COR"
        h.addAngle(coronal, narrow)
        press(h, "g", coronal)
        XCTAssertEqual(h.presenter.copied.last, "Sistema ventricular: ângulo caloso de 74° (reduzido, abaixo de 90°).")
        XCTAssertTrue(try XCTUnwrap(h.presenter.shown.last).text.contains("hidrocefalia de pressão normal"))
        XCTAssertEqual(coronal.stubROIs.map(\.name), ["Ângulo caloso"])
        // Ajustada e medida de novo: a mesma frase muda, sem repetir.
        coronal.stubROIs[0] = h.mark(coronal.stubGeometry, .angle, "Ângulo caloso", wide)
        press(h, "g", coronal)
        XCTAssertEqual(h.presenter.copied.last, "Sistema ventricular: ângulo caloso de 106° (não reduzido).")
        XCTAssertEqual(h.plugin.reports.book(for: "study-1")?.ordered.map(\.kind), [.callosalAngle])
        }
    }

    /// A janela em que se está não tem nada: vale o ângulo da janela ao lado ou o do corte de onde se rolou.
    func testAngleInAnotherWindowAndOnAnotherSlice() throws {
        try onMain { h in
        let coronal = h.addCoronal()
        coronal.stubSeries.seriesDescription = "CRANIO COR"
        let axial = h.addViewer()
        h.addAngle(coronal, narrow)
        press(h, "g", axial)
        XCTAssertTrue(try XCTUnwrap(h.presenter.copied.last).contains("ângulo caloso de 74°"))
        XCTAssertEqual(coronal.stubROIs.map(\.name), ["Ângulo caloso"])
        coronal.stubROIs = []
        h.addAngle(coronal, wide, slice: 8)
        press(h, "g", coronal)
        XCTAssertTrue(try XCTUnwrap(h.presenter.copied.last).contains("ângulo caloso de 106°"))
        }
    }

    /// Com o MPR na frente, vale o que está desenhado nele, mesmo que a série de trás já tenha uma medida.
    func testAngleInTheMPRInFront() throws {
        try onMain { h in
        let like = h.addCoronal()
        h.context.stubViewers = []
        let axial = h.addViewer()
        h.addLine(axial, 100, 100, 123, 100)
        press(h, "g", axial)
        XCTAssertEqual(h.presenter.copied.last, "2,3 cm")
        let angle = h.mark(like.stubGeometry, .angle, "Ângulo 1", narrow)
        openMPR(h, axial, coronal: [angle], like: like)
        h.desk.isReconstructionInFront = true
        for _ in 0..<2 {
            try h.context.stubRun(NeuroLaudoPlugin.Command.measure)
            XCTAssertTrue(try XCTUnwrap(h.presenter.copied.last).contains("ângulo caloso de 74°"), h.presenter.copied.last ?? "")
        }
        // De volta à série, G refaz a medida dela, e não a do MPR, que continua aberto atrás.
        h.desk.isReconstructionInFront = false
        press(h, "g", axial)
        XCTAssertEqual(h.presenter.copied.last, "2,3 cm")
        XCTAssertEqual(axial.stubROIs.map(\.name), ["Lesão 1"])
        XCTAssertEqual(h.plugin.reports.book(for: "study-1")?.ordered.map(\.kind), [.lesion, .callosalAngle])
        }
    }

    /// Sem nada na série, o ângulo do MPR vale mesmo que ele não esteja na frente.
    func testAngleInTheMPRBehind() throws {
        try onMain { h in
        let like = h.addCoronal()
        h.context.stubViewers = []
        let axial = h.addViewer()
        openMPR(h, axial, coronal: [h.mark(like.stubGeometry, .angle, "Ângulo 1", wide)], like: like)
        press(h, "g", axial)
        XCTAssertTrue(try XCTUnwrap(h.presenter.copied.last).contains("ângulo caloso de 106°"))
        }
    }

    /// No MPR o IsiX não deixa mudar o nome da linha: o complemento lembra, e medir de novo não cria outra lesão.
    func testMeasuringTwiceInTheMPRIsTheSameMeasure() throws {
        try onMain { h in
        let like = h.addCoronal()
        h.context.stubViewers = []
        let axial = h.addViewer()
        let line = h.mark(axial.stubGeometry, .line, "Medição 1", [(100, 100), (123, 100)])
        let evans = [h.mark(like.stubGeometry, .line, "Medição 2", [(40, 100), (160, 100)]),
                     h.mark(like.stubGeometry, .line, "Medição 3", [(80, 80), (122, 80)])]
        h.desk.isReconstructionInFront = true
        openMPR(h, axial, axial: [line], coronal: [], like: like)
        for _ in 0..<3 { try h.context.stubRun(NeuroLaudoPlugin.Command.measure) }
        XCTAssertEqual(h.plugin.reports.book(for: "study-1")?.numbers(of: .lesion), [1])
        // As outras medidas também são reconhecidas ali.
        openMPR(h, axial, axial: [line], coronal: evans, like: like)
        try h.context.stubRun(NeuroLaudoPlugin.Command.measure)
        XCTAssertTrue(try XCTUnwrap(h.presenter.copied.last).contains("índice de Evans de 0,35"), h.presenter.copied.last ?? "")
        }
    }

    func testCobbToolInASpineExam() throws {
        try onMain { h in
        let viewer = spine(h)
        h.addCobb(viewer, curve)
        press(h, "g", viewer)
        XCTAssertEqual(h.presenter.copied.last, "32°", "só o número, para o meio da frase ditada")
        let notice = try XCTUnwrap(h.presenter.shown.last)
        XCTAssertTrue(notice.text.contains("deitado"), notice.text)
        XCTAssertEqual(viewer.stubROIs.map(\.name), ["Curvatura 1"])
        press(h, "f", viewer)
        XCTAssertEqual(h.presenter.copied.last, "Alinhamento: ângulo de Cobb de 32°.")
        // A segunda curva, em outro corte, com uma linha em cada platô.
        viewer.stubSeries.currentSlice = 12
        h.addLine(viewer, 100, 100, 140, 107, slice: 12)
        h.addLine(viewer, 100, 190, 140, 183, slice: 12)
        press(h, "g", viewer)
        XCTAssertEqual(h.presenter.copied.last, "20°")
        XCTAssertEqual(viewer.stubROIs.map(\.name), ["Curvatura 1", "Curvatura 2", "Curvatura 2"])
        press(h, "f", viewer)
        XCTAssertEqual(h.presenter.copied.last,
                       "Alinhamento, curvatura 1: ângulo de Cobb de 32°.\nAlinhamento, curvatura 2: ângulo de Cobb de 20°.")
        // Refazer não cria uma terceira, e as linhas dela não são eixos de hematoma.
        press(h, "g", viewer)
        XCTAssertEqual(h.presenter.copied.last, "20°")
        XCTAssertEqual(h.plugin.reports.book(for: "study-1")?.numbers(of: .cobb), [1, 2])
        XCTAssertTrue(try h.problem(NeuroLaudoPlugin.Command.hematoma, viewer: viewer).contains("encontrei 0"))
        }
    }

    /// Um ângulo que o complemento não sabe o que é: só o número, sem frase no laudo, e a próxima medida não se confunde com ele.
    func testAnUnknownAngleIsOnlyANumber() throws {
        try onMain { h in
        let axial = h.addViewer()
        h.addAngle(axial, narrow)
        press(h, "g", axial)
        XCTAssertEqual(h.presenter.copied.last, "74°")
        XCTAssertNil(h.plugin.reports.book(for: "study-1"))
        h.addLine(axial, 100, 100, 123, 100)
        press(h, "g", axial)
        XCTAssertEqual(h.presenter.copied.last, "2,3 cm")
        }
    }

    /// Um ângulo e uma linha ainda sem medir no mesmo corte: primeiro o que se desenhou por último, que fica selecionado.
    func testTheLastDrawnMarkIsMeasuredFirst() throws {
        for lineIsLast in [true, false] {
            try onMain { h in
            let coronal = h.addCoronal()
            coronal.stubSeries.seriesDescription = "CRANIO COR"
            h.addAngle(coronal, narrow, selected: !lineIsLast)
            h.addLine(coronal, 100, 100, 123, 100, selected: lineIsLast)
            press(h, "g", coronal)
            XCTAssertEqual(h.presenter.copied.last == "2,3 cm", lineIsLast, h.presenter.copied.last ?? "")
            press(h, "g", coronal)
            XCTAssertEqual(h.presenter.copied.last == "2,3 cm", !lineIsLast, "G de novo mede a outra")
            }
        }
    }

    /// Num exame cujo nome não diz a região, N C diz que o ângulo é o caloso.
    func testCorpusCallosumKeyReadsAnAngle() throws {
        try onMain { h in
        let viewer = h.addCoronal()
        viewer.stubSeries.seriesDescription = "SERIE 5"
        h.addAngle(viewer, narrow)
        press(h, "nc", viewer)
        XCTAssertTrue(try XCTUnwrap(h.presenter.copied.last).contains("ângulo caloso de 74°"))
        XCTAssertEqual(viewer.stubROIs.map(\.name), ["Ângulo caloso"])
        viewer.stubROIs = []
        XCTAssertTrue(try h.problem(NeuroLaudoPlugin.Command.callosal, viewer: viewer).contains("quatro medidas"))
        }
    }

    /// A marca feita antes tem nome: selecionada, é ela que G refaz, e não a primeira do corte.
    func testTheSelectedKnownMarkIsTheOneMeasuredAgain() throws {
        try onMain { h in
        let viewer = h.addViewer()
        h.addLine(viewer, 100, 100, 123, 100)
        press(h, "g", viewer)
        h.addLine(viewer, 200, 200, 231, 200)
        press(h, "g", viewer)
        XCTAssertEqual(h.presenter.copied.last, "3,1 cm")
        press(h, "g", viewer)
        XCTAssertEqual(h.presenter.copied.last, "3,1 cm", "sem seleção, a última desenhada")
        viewer.stubROIs[0].isSelected = true
        press(h, "g", viewer)
        XCTAssertEqual(h.presenter.copied.last, "2,3 cm")
        }
    }

    /// A mesma série em duas janelas mostra a mesma marca duas vezes: é uma curvatura só.
    func testTheSameSeriesInTwoWindowsIsOneCurve() throws {
        try onMain { h in
        let left = spine(h), right = spine(h)
        for viewer in [left, right] { h.addCobb(viewer, curve) }
        for viewer in [left, right, left] { press(h, "g", viewer) }
        XCTAssertEqual(h.plugin.reports.book(for: "study-1")?.numbers(of: .cobb), [1])
        XCTAssertEqual((left.stubROIs + right.stubROIs).map(\.name), ["Curvatura 1", "Curvatura 1"])
        }
    }

    /// A ferramenta de Cobb no coronal do encéfalo: o ângulo caloso é o do V, mesmo obtuso, e não o agudo entre as duas linhas.
    func testCobbToolOverTheVentriclesIsTheCallosalAngle() throws {
        try onMain { h in
        let coronal = h.addCoronal()
        coronal.stubSeries.seriesDescription = "CRANIO COR"
        h.addCobb(coronal, [(132, 94), (100, 70), (148, 94), (180, 70)])
        press(h, "g", coronal)
        XCTAssertTrue(try XCTUnwrap(h.presenter.copied.last).contains("ângulo caloso de 106°"), h.presenter.copied.last ?? "")
        }
    }

    /// As letras das medidas também leem o MPR e a janela ao lado, quando não há nada desenhado na imagem em que se está.
    func testTheOtherKeysReadTheMPRAndTheWindowBeside() throws {
        try onMain { h in
        let like = h.addCoronal()
        h.context.stubViewers = []
        let axial = h.addViewer()
        let marks = { (points: [[(Double, Double)]]) in points.map { h.mark(like.stubGeometry, .line, "Medição 1", $0) } }
        openMPR(h, axial, coronal: marks([[(40, 100), (160, 100)], [(80, 80), (122, 80)]]), like: like)
        press(h, "ni", axial)
        XCTAssertTrue(try XCTUnwrap(h.presenter.copied.last).contains("índice de Evans de 0,35"))
        openMPR(h, axial, coronal: marks([[(60, 100), (62, 100)], [(60, 140), (65, 140)]]), like: like)
        press(h, "ns", axial)
        XCTAssertTrue(try XCTUnwrap(h.presenter.copied.last).contains("pelo critério NASCET"), h.presenter.copied.last ?? "")
        h.context.stubMPRWindows = []
        let beside = h.addViewer(series: "beside")
        h.addLine(beside, 128, 40, 128, 220)
        h.addPoint(beside, 136, 128)
        press(h, "nm", axial)
        XCTAssertTrue(try XCTUnwrap(h.presenter.copied.last).contains("desvio de 8,0 mm"), h.presenter.copied.last ?? "")
        // Com alguma coisa desenhada onde se está, é dela que se fala.
        h.addLine(axial, 100, 100, 123, 100)
        XCTAssertTrue(try h.problem(NeuroLaudoPlugin.Command.evans, viewer: axial).contains("encontrei 1"))
        }
    }

    /// Duas medidas no mesmo corte: cada uma se refaz com as linhas dela.
    func testEachMeasureOfASliceIsMeasuredAgainWithItsOwnLines() throws {
        try onMain { h in
        let viewer = h.addViewer()
        h.addLine(viewer, 40, 200, 160, 200)
        h.addLine(viewer, 80, 180, 122, 180)
        press(h, "g", viewer)
        h.addLine(viewer, 100, 100, 123, 100)
        press(h, "g", viewer)
        XCTAssertEqual(h.presenter.copied.last, "2,3 cm")
        press(h, "ni", viewer)
        XCTAssertTrue(try XCTUnwrap(h.presenter.copied.last).contains("índice de Evans de 0,35"))
        press(h, "g", viewer)
        XCTAssertEqual(h.presenter.copied.last, "2,3 cm", "sem seleção, a última desenhada")
        viewer.stubROIs[0].isSelected = true
        press(h, "g", viewer)
        XCTAssertTrue(try XCTUnwrap(h.presenter.copied.last).contains("índice de Evans de 0,35"))
        }
    }

    /// G depois de cada platô: duas lesões. Com as duas linhas selecionadas, é Cobb.
    func testEndplatesMeasuredOneByOneBecomeCobbWhenSelected() throws {
        try onMain { h in
        let viewer = spine(h)
        for (x0, y0, x1, y1) in [(100.0, 100.0, 138.45, 111.03), (100.0, 191.03, 138.45, 180.0)] {
            h.addLine(viewer, x0, y0, x1, y1)
            press(h, "g", viewer)
        }
        XCTAssertEqual(viewer.stubROIs.map(\.name), ["Lesão 1", "Lesão 2"])
        h.selectAll(viewer)
        press(h, "g", viewer)
        XCTAssertEqual(h.presenter.copied.last, "32°")
        XCTAssertEqual(viewer.stubROIs.map(\.name), ["Curvatura 1", "Curvatura 1"])
        XCTAssertEqual(h.plugin.reports.book(for: "study-1")?.ordered.map(\.kind), [.cobb])
        }
    }

    func testADeletedCurveIsReplacedOnlyInTheSamePlane() throws {
        try onMain { h in
        let coronal = spine(h), sagittal = h.addViewer(modality: "MR", series: "sag", description: "COLUNA SAG T2")
        sagittal.stubGeometry = IsiXImageGeometry(columns: 512, rows: 512, columnSpacing: 1, rowSpacing: 1,
                                                  imagePosition: IsiXVector3(x: 20, y: -100, z: 200), rowDirection: IsiXVector3(x: 0, y: 1, z: 0),
                                                  columnDirection: IsiXVector3(x: 0, y: 0, z: -1), sliceThickness: 5, sliceInterval: 5, sliceLocation: 0)
        h.addCobb(coronal, curve)
        press(h, "g", coronal)
        coronal.stubROIs = []
        // A cifose, no sagital, nos mesmos níveis: outra medida.
        h.addCobb(sagittal, [(100, 100), (138.45, 107), (100, 187), (138.45, 180)])
        press(h, "g", sagittal)
        XCTAssertEqual(h.plugin.reports.book(for: "study-1")?.numbers(of: .cobb), [1, 2])
        // Um nível acima, no coronal: a mesma curva, refeita.
        h.addCobb(coronal, curve.map { ($0.0, $0.1 - 12) })
        press(h, "g", coronal)
        XCTAssertEqual(coronal.stubROIs.map(\.name), ["Curvatura 1"])
        XCTAssertEqual(h.plugin.reports.book(for: "study-1")?.numbers(of: .cobb), [1, 2])
        // Bem abaixo, com a primeira apagada: outra curva.
        coronal.stubROIs = []
        h.addCobb(coronal, curve.map { ($0.0, $0.1 + 120) })
        press(h, "g", coronal)
        XCTAssertEqual(coronal.stubROIs.map(\.name), ["Curvatura 3"])
        }
    }

    /// Duas curvas de níveis vizinhos: apagar uma e medir a outra de novo não troca a frase, e o aviso não diz que trocou.
    func testMeasuringACurveAgainSaysNothingOfTheDeletedOne() throws {
        try onMain { h in
        let viewer = spine(h)
        h.addCobb(viewer, curve)
        press(h, "g", viewer)
        h.addCobb(viewer, curve.map { ($0.0, $0.1 + 12) })
        press(h, "g", viewer)
        XCTAssertEqual(viewer.stubROIs.map(\.name), ["Curvatura 1", "Curvatura 2"])
        viewer.stubROIs.removeFirst()
        press(h, "g", viewer)
        XCTAssertFalse(try XCTUnwrap(h.presenter.shown.last).text.contains("No lugar"))
        XCTAssertEqual(h.plugin.reports.book(for: "study-1")?.numbers(of: .cobb), [1, 2])
        }
    }

    /// No MPR, um clique em cima da linha de um eixo (no caloso, o vértice) gira o eixo e não vira ponto.
    func testAnAngleWithoutOneOfItsPointsSaysWhatIsMissing() throws {
        try onMain { h in
        let sagittal = h.addViewer(series: "t1"), coronal = h.addCoronal()
        h.context.stubViewers.removeAll { $0.id == coronal.id }
        openMPR(h, sagittal, coronal: [h.mark(coronal.stubGeometry, .angle, "Ângulo 1", [(110, 60), (170, 60)])], like: coronal)
        h.desk.isReconstructionInFront = true
        let problem = try h.problem(NeuroLaudoPlugin.Command.measure, viewer: sagittal)
        XCTAssertTrue(problem.contains("falta um ponto"), problem)
        XCTAssertTrue(problem.contains("barra de espaço"), problem)

        // Na janela da série não há eixo a esconder.
        h.context.stubMPRWindows = []
        h.desk.isReconstructionInFront = false
        h.addAngle(sagittal, [(110, 60), (140, 100)])
        let plain = try h.problem(NeuroLaudoPlugin.Command.measure, viewer: sagittal)
        XCTAssertTrue(plain.contains("falta um ponto"), plain)
        XCTAssertFalse(plain.contains("barra de espaço"), plain)
        sagittal.stubROIs = []
        h.addCobb(sagittal, [(100, 100), (138, 111), (100, 191)])
        let cobb = try h.problem(NeuroLaudoPlugin.Command.measure, viewer: sagittal)
        XCTAssertTrue(cobb.contains("quatro cliques"), cobb)
        }
    }

    func testTheHintInTheMPRTellsHowToDrawWithoutTheAxes() throws {
        try onMain { h in
        let sagittal = h.addViewer(series: "t1"), coronal = h.addCoronal()
        openMPR(h, sagittal, coronal: [], like: coronal)
        XCTAssertFalse(try h.problem(NeuroLaudoPlugin.Command.measure, viewer: sagittal).contains("eixos"))
        h.desk.isReconstructionInFront = true
        XCTAssertTrue(try h.problem(NeuroLaudoPlugin.Command.measure, viewer: sagittal).contains("dois cliques no plano"))
        }
    }

    func testTheHintFollowsTheRegion() throws {
        try onMain { h in
        let head = h.addViewer()
        XCTAssertTrue(try h.problem(NeuroLaudoPlugin.Command.measure, viewer: head).contains("ângulo caloso"))
        let spine = spine(h)
        XCTAssertTrue(try h.problem(NeuroLaudoPlugin.Command.measure, viewer: spine).contains("Cobb"))
        }
    }
}
