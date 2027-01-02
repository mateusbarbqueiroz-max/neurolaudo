import XCTest
import IsiXPluginKit
@testable import NeuroLaudo

/// Os níveis da coluna na tela: a tecla R, os cliques no sagital e o que aparece escrito em cada janela.
final class SpineMarkingTests: XCTestCase {
    /// Os discos de T12-L1 a L5-S1 no sagital (pixels de 1 mm: y do paciente = coluna − 100, z = 200 − linha).
    private static let discs: [(x: Double, y: Double)] = [(110, 20), (104, 55), (100, 91), (101, 127), (106, 162), (122, 194)]

    /// Um exame de coluna com um sagital e um axial abertos.
    @MainActor private struct Scene {
        let h: Harness
        let sagittal: IsiXViewer
        let axial: IsiXViewer

        init(exam: String = "RM COLUNA LOMBAR", sagittalName: String = "SAG T2") throws {
            h = try Harness()
            h.context.stubDatabase.stubStudies = [IsiXStudy(stubUID: "study-1", patientID: "1", studyDescription: exam, studyDate: nil, modalities: ["MR"])]
            axial = h.addViewer(modality: "MR", series: "series-ax", description: "AX T2")
            sagittal = h.addSagittal()
            sagittal.stubSeries.seriesDescription = sagittalName
        }

        /// O que está escrito em uma janela.
        func labels(_ viewer: IsiXViewer) -> [ImageLabel] {
            h.presenter.drawn = []
            viewer.stubDraw()
            return h.presenter.drawn
        }

        func texts(_ viewer: IsiXViewer) -> [String] { labels(viewer).map(\.text) }

        /// O nível escrito no axial na altura `z`.
        func level(at z: Double) -> String? {
            axial.stubGeometry.imagePosition.z = z
            let labels = labels(axial)
            XCTAssertLessThanOrEqual(labels.count, 1)
            return labels.first?.text
        }

        func hint() -> String? { labels(sagittal).first { $0.style == .hint }?.text }

        func names() -> [String] { labels(sagittal).filter { $0.style == .disc }.map(\.text) }

        @discardableResult
        func click(_ indices: [Int]) -> [Bool] { indices.map { h.context.stubClick(sagittal, SpineMarkingTests.discs[$0].x, SpineMarkingTests.discs[$0].y) } }

        func start() throws { try h.context.stubRun("niveis-coluna", viewer: sagittal) }
    }

    private func onMain(_ body: @MainActor () throws -> Void) rethrows { try MainActor.assumeIsolated(body) }

    func testClicksOnTheSagittalNameTheAxialSlices() throws {
        try onMain {
            let s = try Scene()
            XCTAssertTrue(s.texts(s.sagittal).isEmpty)
            XCTAssertFalse(s.h.context.stubClick(s.sagittal, 122, 194), "antes da tecla, o clique é do IsiX")
            try s.start()
            XCTAssertTrue(s.h.presenter.shown.isEmpty, "a instrução fica na imagem")
            XCTAssertEqual(s.hint()?.contains("L5-S1"), true)
            XCTAssertNil(s.level(at: 38))
            XCTAssertEqual(s.click([5, 4]), [true, true])
            XCTAssertEqual(s.names(), ["L4-L5", "L5-S1"])
            s.click([0, 2, 1, 3])
            XCTAssertEqual(s.names(), ["T12-L1", "L1-L2", "L2-L3", "L3-L4", "L4-L5", "L5-S1"])
            // O axial já mostra o nível, com o modo ligado ou não.
            for (z, name) in [(38.0, "L4-L5"), (55, "L4"), (6, "L5-S1"), (-60, nil)] { XCTAssertEqual(s.level(at: z), name, "z = \(z)") }
            XCTAssertEqual(s.labels(s.axial), [])
            s.axial.stubGeometry.imagePosition.z = 38
            XCTAssertEqual(s.labels(s.axial), [ImageLabel(text: "L4-L5", style: .level, place: .top)])
            XCTAssertTrue(s.sagittal.stubROIs.isEmpty, "não são marcas do IsiX")
        }
    }

    func testEnterEnds() throws {
        try onMain {
            let s = try Scene()
            try s.start()
            s.click([5, 4, 3, 2, 1, 0])
            XCTAssertTrue(s.h.context.stubPress("\r", code: 36, viewer: s.sagittal))
            XCTAssertNil(s.hint())
            XCTAssertEqual(s.names().count, 6, "os nomes ficam no sagital")
            XCTAssertFalse(s.labels(s.sagittal).contains(where: \.showsDot))
            XCTAssertFalse(s.h.context.stubClick(s.sagittal, 110, 20), "o clique volta a ser do IsiX")
            let notice = try XCTUnwrap(s.h.presenter.shown.last)
            XCTAssertTrue(notice.text.hasPrefix("T12-L1 a L5-S1."), notice.text)
            XCTAssertTrue(s.h.presenter.copied.isEmpty, "nada a colar")
            XCTAssertEqual(s.level(at: 73), "L3-L4")
            // Enter, fora do modo, é do IsiX.
            XCTAssertFalse(s.h.context.stubPress("\r", code: 36, viewer: s.sagittal))
        }
    }

    /// Quem marcou os discos e vai ao axial terminou; o clique lá é do IsiX.
    func testAClickOnTheAxialEnds() throws {
        try onMain {
            let s = try Scene()
            try s.start()
            s.click([5, 4])
            XCTAssertFalse(s.h.context.stubClick(s.axial, 200, 200))
            XCTAssertNil(s.hint())
            XCTAssertEqual(s.h.presenter.shown.count, 1)
            XCTAssertEqual(s.level(at: 38), "L4-L5")
        }
    }

    /// O primeiro clique em outra janela só a traz para a frente: com o axial na frente, as setas e as letras já são do IsiX.
    func testAKeyOnTheAxialEnds() throws {
        try onMain {
            for (code, text) in [(UInt16(126), ""), (125, ""), (37, "l"), (51, ""), (124, "")] {
                let s = try Scene()
                try s.start()
                s.click([5, 4])
                XCTAssertFalse(s.h.context.stubPress(text, code: code, viewer: s.axial), "tecla \(code)")
                XCTAssertNil(s.hint())
                XCTAssertEqual(s.names(), ["L4-L5", "L5-S1"])
                XCTAssertEqual(s.h.presenter.shown.count, 1)
            }
            // Enter só termina; Esc desiste, onde quer que se esteja.
            for (code, names) in [(UInt16(36), ["L4-L5", "L5-S1"]), (53, [])] {
                let s = try Scene()
                try s.start()
                s.click([5, 4])
                XCTAssertTrue(s.h.context.stubPress("", code: code, viewer: s.axial))
                XCTAssertNil(s.hint())
                XCTAssertEqual(s.names(), names)
            }
        }
    }

    func testKeysWhileMarking() throws {
        try onMain {
            let s = try Scene()
            @MainActor func press(_ code: UInt16, _ text: String = "") -> Bool { s.h.context.stubPress(text, code: code, viewer: s.sagittal) }
            XCTAssertFalse(press(126), "fora do modo, as setas são do IsiX")
            try s.start()
            // Uma vértebra de transição: o primeiro disco é L4-L5.
            XCTAssertTrue(press(126))
            XCTAssertEqual(s.hint()?.contains("L4-L5"), true)
            s.click([5, 4])
            XCTAssertEqual(s.names(), ["L3-L4", "L4-L5"])
            XCTAssertTrue(press(125))
            XCTAssertEqual(s.names(), ["L4-L5", "L5-S1"])
            XCTAssertTrue(press(51))
            XCTAssertEqual(s.names(), ["L5-S1"])
            // Em outra parte da coluna.
            XCTAssertTrue(press(8, "c"))
            XCTAssertEqual(s.names(), ["C2-C3"])
            XCTAssertTrue(press(17, "t"))
            XCTAssertEqual(s.names(), ["T12-L1"])
            XCTAssertTrue(press(37, "l"))
            XCTAssertEqual(s.names(), ["L5-S1"])
            // Esc desiste do que foi marcado agora.
            XCTAssertTrue(press(53))
            XCTAssertNil(s.hint())
            XCTAssertTrue(s.names().isEmpty)
            XCTAssertTrue(s.h.presenter.shown.isEmpty)
        }
    }

    /// Repetir a tecla continua a marcação; desistir volta ao que já estava pronto.
    func testMarkingAgain() throws {
        try onMain {
            let s = try Scene()
            try s.start()
            s.click([5, 4])
            try s.start()
            XCTAssertNil(s.hint(), "a segunda tecla termina")
            XCTAssertEqual(s.names(), ["L4-L5", "L5-S1"])
            try s.start()
            s.click([3])
            XCTAssertEqual(s.names(), ["L3-L4", "L4-L5", "L5-S1"])
            XCTAssertTrue(s.h.context.stubPress("\u{1b}", code: 53, viewer: s.sagittal))
            XCTAssertEqual(s.names(), ["L4-L5", "L5-S1"])
        }
    }

    func testDragging() throws {
        try onMain {
            let s = try Scene()
            try s.start()
            s.click([5])
            XCTAssertTrue(s.h.context.stubClick(s.sagittal, 122, 190, through: [IsiXPixelPoint(x: 120, y: 186), IsiXPixelPoint(x: 118, y: 180)]))
            XCTAssertEqual(s.names(), ["L5-S1"])
            let label = try XCTUnwrap(s.labels(s.sagittal).first)
            guard case .beside(let disc, let text) = label.place else { return XCTFail("\(label)") }
            XCTAssertEqual(disc, IsiXPixelPoint(x: 118, y: 180))
            XCTAssertLessThan(text.x, 118 - 15, "na frente da coluna")
            XCTAssertEqual(text.y, 180, accuracy: 1e-6)
            XCTAssertTrue(label.showsDot)
            // Com uma tecla modificadora, o clique é do IsiX.
            XCTAssertFalse(s.h.context.stubClick(s.sagittal, 100, 60, modifiers: [.command]))
            XCTAssertEqual(s.names(), ["L5-S1"])
        }
    }

    func testMissingDiscIsTold() throws {
        try onMain {
            let s = try Scene()
            try s.start()
            s.click([5, 4, 2, 1])
            XCTAssertEqual(s.hint()?.contains("entre L3-L4 e L4-L5"), true)
            s.h.context.stubPress("\r", code: 36, viewer: s.sagittal)
            XCTAssertEqual(s.h.presenter.shown.last?.text.contains("parece faltar um disco entre L3-L4 e L4-L5"), true)
        }
    }

    func testCervical() throws {
        try onMain {
            let s = try Scene(exam: "RM COLUNA CERVICAL")
            try s.start()
            XCTAssertEqual(s.hint()?.contains("C2-C3"), true)
            for line in [100.0, 117, 134] { s.h.context.stubClick(s.sagittal, 100, line) }
            XCTAssertEqual(s.names(), ["C2-C3", "C3-C4", "C4-C5"])
        }
    }

    /// Duas partes da coluna no mesmo exame: cada uma tem a sua contagem, e a de cima continua para baixo.
    func testTwoPartsOfTheSpine() throws {
        try onMain {
            let s = try Scene(exam: "RM COLUNA CERVICAL E LOMBAR", sagittalName: "SAG T2 CERVICAL")
            let lower = s.h.addSagittal(series: "series-sag-l")
            lower.stubSeries.seriesDescription = "SAG T2 LOMBAR"
            lower.stubGeometry.imagePosition.z = -200
            try s.start()
            for line in [100.0, 117] { s.h.context.stubClick(s.sagittal, 100, line) }
            for line in [194.0, 162] { s.h.context.stubClick(lower, 110, line) }
            XCTAssertEqual(s.names(), ["C2-C3", "C3-C4", "L4-L5", "L5-S1"])
            XCTAssertEqual(s.level(at: 83), "C3-C4")
            XCTAssertEqual(s.level(at: -362), "L4-L5")
            s.h.context.stubPress("\r", code: 36, viewer: s.sagittal)
            XCTAssertEqual(s.h.presenter.shown.last?.text.hasPrefix("C2-C3 a C3-C4; L4-L5 a L5-S1."), true)
        }
    }

    // MARK: a coluna em mais de uma janela

    /// Os nomes escritos em uma janela sagital.
    @MainActor private static func names(_ s: Scene, _ viewer: IsiXViewer) -> [String] { s.labels(viewer).filter { $0.style == .disc }.map(\.text) }

    /// A cervical marcada até C7-T1 e a torácica em outra janela, com o meio dela 200 mm abaixo.
    @MainActor private static func cervicalAndThoracic() throws -> (s: Scene, lower: IsiXViewer) {
        let s = try Scene(exam: "RM COLUNA CERVICAL E TORACICA", sagittalName: "SAG T2 CERVICAL")
        let lower = s.h.addSagittal(series: "series-sag-t")
        lower.stubSeries.seriesDescription = "SAG T2 TORACICA"
        try s.start()
        for line in [100.0, 117, 134, 150, 166, 184] { s.h.context.stubClick(s.sagittal, 100, line) }
        XCTAssertEqual(s.names().last, "C7-T1")
        return (s, lower)
    }

    /// Quem passa da cervical para a torácica e pula o T1-T2 continua a mesma contagem, e o aviso diz que falta um disco.
    func testSkippingTheFirstDiscOfTheNextWindow() throws {
        try onMain {
            let (s, lower) = try Self.cervicalAndThoracic()
            s.h.context.stubClick(lower, 104, 184 + 39)
            XCTAssertEqual(Self.names(s, lower).last, "T1-T2?")
            XCTAssertEqual(s.hint()?.contains("entre C7-T1 e T1-T2"), true, s.hint() ?? "")
            s.h.context.stubClick(lower, 104, 184 + 19)
            XCTAssertEqual(Array(Self.names(s, lower).suffix(3)), ["C7-T1", "T1-T2", "T2-T3"])
        }
    }

    /// Duas contagens que não combinam: entre o C7-T1 e o "T12-L1" só cabem cinco discos. Os nomes das duas ficam com "?".
    func testTwoCountsThatDoNotAgree() throws {
        try onMain {
            let (s, lower) = try Self.cervicalAndThoracic()
            s.h.context.stubClick(lower, 108, 184 + 105)
            XCTAssertEqual(Self.names(s, lower), ["C2-C3?", "C3-C4?", "C4-C5?", "C5-C6?", "C6-C7?", "C7-T1?", "T12-L1?"])
            XCTAssertEqual(s.hint()?.contains("não combinam"), true, s.hint() ?? "")
            XCTAssertEqual(s.level(at: 16), "C7-T1?")
            // Sete vezes para cima: é o T5-T6.
            for _ in 0..<7 { s.h.context.stubPress("", code: 126, viewer: lower) }
            XCTAssertEqual(Self.names(s, lower), ["C2-C3", "C3-C4", "C4-C5", "C5-C6", "C6-C7", "C7-T1", "T5-T6"])
            XCTAssertEqual(s.level(at: 16), "C7-T1")
            s.h.context.stubPress("", code: 125, viewer: lower)
            s.h.context.stubPress("", code: 125, viewer: lower)
            s.h.context.stubPress("\r", code: 36, viewer: lower)
            XCTAssertEqual(s.h.presenter.shown.last?.text.contains("não combinam"), true, s.h.presenter.shown.last?.text ?? "")
        }
    }

    /// Duas janelas de nome igual, que não dizem a parte da coluna, com a lombar já marcada na de baixo.
    @MainActor private static func sameNames() throws -> (s: Scene, upper: IsiXViewer) {
        let s = try Scene(exam: "RM COLUNA TOTAL")
        let upper = s.h.addSagittal(series: "series-sag-c")
        upper.stubSeries.seriesDescription = "SAG T2"
        upper.stubGeometry.imagePosition.z = 200 + 470
        try s.start()
        s.click([5, 4, 3, 2])
        XCTAssertEqual(s.names(), ["L2-L3", "L3-L4", "L4-L5", "L5-S1"])
        return (s, upper)
    }

    /// C, com a cervical na frente, começa outra contagem: a lombar não muda de nome.
    func testTheLetterStartsAnotherCountInTheOtherWindow() throws {
        try onMain {
            let (s, upper) = try Self.sameNames()
            XCTAssertTrue(s.h.context.stubPress("c", code: 8, viewer: upper))
            XCTAssertEqual(s.names(), ["L2-L3", "L3-L4", "L4-L5", "L5-S1"])
            for line in [100.0, 117, 134] { s.h.context.stubClick(upper, 100, line) }
            XCTAssertEqual(s.names(), ["L2-L3", "L3-L4", "L4-L5", "L5-S1", "C2-C3", "C3-C4", "C4-C5"])
            // De volta à lombar: o disco seguinte é dela.
            s.click([1])
            XCTAssertEqual(s.names(), ["L1-L2", "L2-L3", "L3-L4", "L4-L5", "L5-S1", "C2-C3", "C3-C4", "C4-C5"])
        }
    }

    /// O clique antes da letra: os nomes não combinam até ela dizer que disco é aquele.
    func testTheClickBeforeTheLetter() throws {
        try onMain {
            let (s, upper) = try Self.sameNames()
            s.h.context.stubClick(upper, 100, 100)
            XCTAssertTrue(s.names().allSatisfy { $0.hasSuffix("?") }, "\(s.names())")
            XCTAssertTrue(s.h.context.stubPress("c", code: 8, viewer: upper))
            XCTAssertEqual(s.names(), ["L2-L3", "L3-L4", "L4-L5", "L5-S1", "C2-C3"])
            // ⌫ tira o da janela de cima e, com ela vazia, o clique na lombar é da lombar.
            s.h.context.stubPress("", code: 51, viewer: upper)
            s.click([1])
            XCTAssertEqual(s.names(), ["L1-L2", "L2-L3", "L3-L4", "L4-L5", "L5-S1"])
        }
    }

    /// Terminada a marcação e começada outra vez, a seta muda os nomes que estão na janela da frente.
    func testTheArrowChangesTheNamesInFront() throws {
        try onMain {
            let (s, upper) = try Self.sameNames()
            s.h.context.stubPress("c", code: 8, viewer: upper)
            for line in [100.0, 117] { s.h.context.stubClick(upper, 100, line) }
            s.h.context.stubPress("\r", code: 36, viewer: upper)
            try s.h.context.stubRun("niveis-coluna", viewer: upper)
            s.h.context.stubPress("", code: 125, viewer: upper)
            XCTAssertEqual(s.names().map { $0.replacingOccurrences(of: "?", with: "") }, ["L2-L3", "L3-L4", "L4-L5", "L5-S1", "C3-C4", "C4-C5"])
        }
    }

    /// Paciente reposicionado no meio do exame: as coordenadas de uma série não valem para a outra.
    func testAnotherFrameOfReference() throws {
        try onMain {
            let s = try Scene()
            try XCTUnwrap(s.h.plugin.levels).reference = { $0 == "series-sag" ? "1.2.3" : "1.2.4" }
            try s.start()
            s.click([5, 4])
            XCTAssertNil(s.level(at: 38))
            s.h.context.stubPress("\r", code: 36, viewer: s.sagittal)
            XCTAssertEqual(s.h.presenter.shown.last?.text.contains("outro posicionamento"), true)
        }
    }

    /// O que já estava marcado aparece também em uma janela aberta depois, e não atrapalha outro exame.
    func testWindowsOpenedLater() throws {
        try onMain {
            let s = try Scene()
            try s.start()
            s.click([5, 4])
            s.h.context.stubPress("\r", code: 36, viewer: s.sagittal)
            let later = s.h.addViewer(modality: "MR", series: "series-ax-t1", description: "AX T1")
            later.stubGeometry.imagePosition.z = 38
            s.h.context.stubEmit(.viewerOpened(later.id), kind: .viewerOpened)
            XCTAssertEqual(s.texts(later), ["L4-L5"])
            // A miniatura troca a série da janela por uma de outro exame.
            s.h.replace(later, series: "series-x", study: "study-2")
            XCTAssertTrue(s.texts(later).isEmpty)
            // O exame fecha e volta.
            s.h.context.stubClose(s.sagittal)
            s.h.context.stubClose(s.axial)
            let again = s.h.addSagittal()
            s.h.context.stubEmit(.viewerOpened(again.id), kind: .viewerOpened)
            XCTAssertEqual(s.texts(again), ["L4-L5", "L5-S1"])
        }
    }

    func testOtherCommandsEndTheMarking() throws {
        try onMain {
            let s = try Scene()
            try s.start()
            s.click([5, 4])
            s.h.addLine(s.sagittal, 100, 100, 100, 130, selected: true)
            try s.h.context.stubRun("medir", viewer: s.sagittal)
            XCTAssertNil(s.hint())
            XCTAssertEqual(s.h.presenter.shown.count, 1, "só o aviso da medida")
            XCTAssertEqual(s.names(), ["L4-L5", "L5-S1"])
            // Fechar o exame também termina.
            try s.start()
            s.h.context.stubClose(s.axial)
            s.h.context.stubClose(s.sagittal)
            let other = s.h.addSagittal(study: "study-2", series: "series-2")
            XCTAssertFalse(s.h.context.stubClick(other, 100, 100))
        }
    }

    /// Com outro exame ao lado, a tecla vale para o da janela da frente.
    func testAnotherExamBeside() throws {
        try onMain {
            let s = try Scene()
            try s.start()
            s.click([5, 4])
            let prior = s.h.addSagittal(study: "study-0", series: "series-0")
            try s.h.context.stubRun("niveis-coluna", viewer: prior)
            XCTAssertNil(s.hint())
            XCTAssertTrue(s.h.context.stubClick(prior, 122, 194))
            XCTAssertEqual(s.labels(prior).filter { $0.style == .disc }.map(\.text), ["L5-S1"])
            XCTAssertEqual(s.names(), ["L4-L5", "L5-S1"])
        }
    }

    func testWithoutASagittal() throws {
        try onMain {
            let h = try Harness()
            h.addViewer(modality: "MR", description: "AX T2")
            XCTAssertTrue(try h.problem("niveis-coluna").contains("sagital"))
        }
    }

    // MARK: MPR

    /// Na TC, a coluna se lê no MPR: os cliques valem no sagital dele, e o nível aparece no axial.
    func testInTheReconstruction() throws {
        try onMain {
            let h = try Harness()
            h.context.stubDatabase.stubStudies = [IsiXStudy(stubUID: "study-1", patientID: "1", studyDescription: "TC COLUNA LOMBAR", studyDate: nil, modalities: ["CT"])]
            let source = h.addViewer(series: "series-ax", description: "AX OSSO")
            source.stubGeometry.imagePosition.z = 38
            var axial = source.stubGeometry
            axial.imagePosition.z = 6
            let sagittal = IsiXImageGeometry(columns: 512, rows: 512, columnSpacing: 1, rowSpacing: 1, imagePosition: IsiXVector3(x: 0, y: -100, z: 200),
                                             rowDirection: IsiXVector3(x: 0, y: 1, z: 0), columnDirection: IsiXVector3(x: 0, y: 0, z: -1),
                                             sliceThickness: 1, sliceInterval: 1, sliceLocation: 0)
            let cross = IsiXVector3(x: 3, y: 20, z: 6)
            let window = IsiXMPRWindow(stubSnapshot: IsiXMPRSnapshot(stubSource: source.id, planes: [
                IsiXMPRPlane(stubIndex: 0, geometry: axial, measurements: []), IsiXMPRPlane(stubIndex: 1, geometry: sagittal, measurements: []),
            ], cross: cross))
            h.context.stubOpenMPR(window)
            @MainActor func texts(_ plane: Int) -> [String] {
                h.presenter.drawn = []
                window.stubDraw(plane)
                return h.presenter.drawn.filter { $0.style != .hint }.map(\.text)
            }
            try h.context.stubRun("niveis-coluna", viewer: source)
            XCTAssertTrue(h.context.stubClick(window, plane: 1, 122, 194))
            XCTAssertTrue(h.context.stubClick(window, plane: 1, 106, 162))
            XCTAssertEqual(texts(1), ["L4-L5", "L5-S1"])
            XCTAssertEqual(h.presenter.drawn.last?.axes, sagittal.pixelPoint(of: cross), "a instrução foge dos eixos do MPR")
            XCTAssertEqual(texts(0), ["L5-S1"])
            XCTAssertEqual(h.presenter.drawn.map(\.axes), [axial.pixelPoint(of: cross)])
            // O IsiX não entrega as teclas do MPR: elas chegam por outro caminho.
            let key = try XCTUnwrap(h.desk.reconstructionKeys)
            XCTAssertTrue(key(KeyPress(keyCode: 51)))
            XCTAssertEqual(texts(1), ["L5-S1"])
            XCTAssertFalse(key(KeyPress(characters: "w", keyCode: 13)))
            XCTAssertTrue(h.context.stubClick(window, plane: 1, 106, 162))
            XCTAssertFalse(h.context.stubClick(window, plane: 0, 100, 100), "no axial, o clique é do MPR e termina")
            XCTAssertFalse(h.context.stubClick(window, plane: 1, 100, 100))
            XCTAssertFalse(key(KeyPress(keyCode: 51)), "⌫ volta a apagar a marca do IsiX")
            // O axial de onde o MPR veio também mostra.
            h.presenter.drawn = []
            source.stubDraw()
            XCTAssertEqual(h.presenter.drawn.map(\.text), ["L4-L5"])
            XCTAssertNil(h.presenter.drawn.first?.axes)
        }
    }
}
