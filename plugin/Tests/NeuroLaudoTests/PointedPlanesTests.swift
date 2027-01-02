import XCTest
import IsiXPluginKit
@testable import NeuroLaudo

/// Y: o MPR no ponto em que está o ponteiro.
final class PointedPlanesTests: XCTestCase {
    private let flair = SeriesPlace(study: "hoje", series: "h-flair")
    private let today = SeriesPlace(study: "hoje", series: "h-t1"), before = SeriesPlace(study: "antes", series: "a-t1")

    /// O T1 de hoje em cortes de 2 mm: sem cabeçalho, o número de imagens diz que são finos.
    @MainActor private static let thin = (try? HeadPhantom(hasLesion: true).slices(.axial(every: 2))) ?? []

    /// Os exames com um FLAIR de 5 mm além do T1 3D, e uma série do de hoje na tela.
    @MainActor private func open(_ h: Harness, _ series: String) throws -> IsiXViewer {
        PlanesExam.load(h)
        let database = h.context.stubDatabase
        for (uid, study) in [("h-flair", "hoje"), ("a-flair", "antes")] {
            database.stubSeries.append(IsiXSeries(stubUID: uid, studyUID: study, description: "Ax T2 FLAIR", modality: "MR", number: 1, imageCount: 30))
            database.stubSeriesSlices[uid] = try (study == "hoje" ? HeadPhantom(hasLesion: true) : HeadPhantom(place: PlanesExam.place)).slices(.axial())
        }
        database.stubSeriesSlices["h-t1"] = Self.thin
        for index in database.stubSeries.indices where database.stubSeries[index].seriesInstanceUID == "h-t1" {
            database.stubSeries[index].imageCount = Self.thin.count
        }
        PlanesExam.answerPlanes(h)
        h.plugin.matchVolumes = PlanesExam.fit
        return try XCTUnwrap(try database.openViewer(forSeries: series))
    }

    @MainActor private func distance(_ a: IsiXVector3?, _ b: Vec3) -> Double { a.map { (Vec3($0) - b).length } ?? .infinity }

    /// O ponto do paciente de um pixel do corte à mostra.
    @MainActor private func point(_ viewer: IsiXViewer, _ x: Double, _ y: Double) throws -> Vec3 {
        Vec3(try viewer.geometry().patientPoint(of: IsiXPixelPoint(x: x, y: y)))
    }

    @MainActor func testThePointedSeriesOpensWithTheCrossThere() async throws {
        let h = try Harness(), viewer = try open(h, "h-t1")
        try viewer.setCurrentSlice(40)
        h.desk.pointed = PointedImage(place: today, pixel: IsiXPixelPoint(x: 12, y: 20))
        XCTAssertTrue(h.context.stubPress("y", viewer: viewer))
        await h.plugin.planesTask?.value
        XCTAssertEqual(h.desk.requests, [.showPlanes(today)])
        XCTAssertLessThan(distance(h.context.stubMPRWindows.last?.stubSnapshot.cross, try point(viewer, 12, 20)), 0.01)
        let notice = try XCTUnwrap(h.presenter.shown.last)
        XCTAssertEqual(notice.title, "MPR")
        XCTAssertTrue(notice.text.contains("ponto apontado"), notice.text)
        XCTAssertEqual(notice.copyText, "")
    }

    /// A lesão do FLAIR de 5 mm, nos três planos do T1 3D, que nem estava na tela.
    @MainActor func testFromAThickSeriesTheThinOneOfTheExamOpens() async throws {
        for isOpen in [false, true] {
            let h = try Harness(), viewer = try open(h, "h-flair")
            if isOpen { _ = try h.context.stubDatabase.openViewer(forSeries: "h-t1") }
            try viewer.setCurrentSlice(20)
            h.desk.pointed = PointedImage(place: flair, pixel: IsiXPixelPoint(x: 10, y: 25))
            XCTAssertTrue(h.context.stubPress("y", viewer: viewer))
            await h.plugin.planesTask?.value
            // A janela nova fica atrás da que se lê: a arrumação da tela não muda.
            XCTAssertEqual(h.desk.requests, (isOpen ? [] : [.openBehind(flair)]) + [.showPlanes(today)])
            XCTAssertEqual(h.context.stubDatabase.stubOpened, ["h-flair", "h-t1"])
            XCTAssertLessThan(distance(h.context.stubMPRWindows.last?.stubSnapshot.cross, try point(viewer, 10, 25)), 0.01)
            let text = try XCTUnwrap(h.presenter.shown.last).text
            XCTAssertTrue(text.contains("t1_mprage_tra") && text.contains("cortes grossos"), text)
        }
    }

    /// Sem cortes finos no exame, nada se abre; a série que só parecia fina fecha de novo.
    @MainActor func testWithoutThinSlicesItSaysSo() async throws {
        for looksThin in [false, true] {
            let h = try Harness(), viewer = try open(h, "h-flair"), database = h.context.stubDatabase
            database.stubSeriesSlices["h-t1"] = try HeadPhantom().slices(.axial())
            if !looksThin { for index in database.stubSeries.indices { database.stubSeries[index].imageCount = 30 } }
            h.desk.pointed = PointedImage(place: flair, pixel: IsiXPixelPoint(x: 10, y: 25))
            XCTAssertTrue(h.context.stubPress("y", viewer: viewer))
            await h.plugin.planesTask?.value
            XCTAssertEqual(h.desk.requests, looksThin ? [.openBehind(flair), .closeWindow(today)] : [])
            let notice = try XCTUnwrap(h.presenter.shown.last)
            XCTAssertEqual(notice.style, .problem)
            XCTAssertTrue(notice.text.contains("cortes finos"), notice.text)
        }
    }

    /// Com o gantry inclinado, o IsiX pergunta se corrige antes de abrir o MPR. Com «Sim», a cruz fica no ponto; com «Não», os planos saem tortos, e o
    /// aviso diz. Y de novo volta às séries nos dois casos.
    @MainActor func testATiltedGantryIsCorrectedByIsiX() async throws {
        for corrects in [true, false] {
            let h = try Harness(), viewer = try open(h, "h-flair")
            h.context.stubDatabase.stubSeriesSlices["h-t1"] = PlanesExam.tilted.today.made
            PlanesExam.answerTilt(h, corrects)
            try viewer.setCurrentSlice(20)
            h.desk.pointed = PointedImage(place: flair, pixel: IsiXPixelPoint(x: 10, y: 25))
            let spot = try point(viewer, 10, 25)
            XCTAssertTrue(h.context.stubPress("y", viewer: viewer))
            await h.plugin.planesTask?.value
            let notice = try XCTUnwrap(h.presenter.shown.last)
            h.advance(5)
            guard !corrects else {
                XCTAssertEqual(h.desk.requests, [.openBehind(flair), .showPlanes(today)])
                XCTAssertEqual(notice.title, "MPR")
                XCTAssertTrue(notice.text.contains("ponto apontado"), notice.text)
                XCTAssertLessThan(distance(h.context.stubMPRWindows.last?.stubSnapshot.cross, spot), 0.01)
                h.desk.requests = []
                h.desk.isReconstructionInFront = true
                h.desk.pointed = nil
                XCTAssertTrue(h.context.stubPress("y", viewer: try XCTUnwrap(h.context.stubViewers.last)))
                XCTAssertEqual(h.desk.requests, [.showSeries([flair])])
                continue
            }
            // O MPR torto fecha, e volta a série em que se apontou.
            XCTAssertEqual(h.desk.requests, [.openBehind(flair), .showPlanes(today), .showSeries([flair]), .closePlanes(today)])
            XCTAssertEqual(h.context.stubMPRWindows.count, 0)
            XCTAssertEqual(notice.style, .problem)
            XCTAssertTrue(notice.text.contains("inclinação do gantry") && notice.text.contains("Sim"), notice.text)
            // Y de novo, agora com «Sim»: abre outro, no ponto.
            PlanesExam.answerTilt(h, true)
            XCTAssertTrue(h.context.stubPress("y", viewer: viewer))
            await h.plugin.planesTask?.value
            XCTAssertEqual(h.context.stubMPRWindows.count, 1)
            XCTAssertLessThan(distance(h.context.stubMPRWindows.last?.stubSnapshot.cross, spot), 0.01)
        }
    }

    /// O MPR que já estava aberto, sem a correção, continuaria torto depois dela: Y abre outro.
    @MainActor func testAnUncorrectedMPRIsReplacedByTheCorrectedOne() async throws {
        let h = try Harness(), viewer = try open(h, "h-flair")
        h.context.stubDatabase.stubSeriesSlices["h-t1"] = PlanesExam.tilted.today.made
        let thin = try XCTUnwrap(try h.context.stubDatabase.openViewer(forSeries: "h-t1")), old = PlanesExam.window(of: thin, cross: IsiXVector3(x: 0, y: 0, z: 0))
        h.context.stubOpenMPR(old)
        PlanesExam.answerTilt(h, true)
        try viewer.setCurrentSlice(20)
        h.desk.pointed = PointedImage(place: flair, pixel: IsiXPixelPoint(x: 10, y: 25))
        let spot = try point(viewer, 10, 25)
        XCTAssertTrue(h.context.stubPress("y", viewer: viewer))
        await h.plugin.planesTask?.value
        XCTAssertEqual(h.desk.requests, [.closePlanes(today), .showPlanes(today)])
        XCTAssertEqual(h.context.stubMPRWindows.count, 1)
        XCTAssertNotEqual(h.context.stubMPRWindows.last?.id, old.id)
        XCTAssertLessThan(distance(h.context.stubMPRWindows.last?.stubSnapshot.cross, spot), 0.01)
    }

    /// Y com o MPR na frente: as séries voltam no ponto em que a cruz ficou, com a que se lia ativa.
    @MainActor func testYAgainGoesBackToTheSeriesAtTheCross() async throws {
        let h = try Harness(), viewer = try open(h, "h-flair")
        try viewer.setCurrentSlice(20)
        h.desk.pointed = PointedImage(place: flair, pixel: IsiXPixelPoint(x: 10, y: 25))
        XCTAssertTrue(h.context.stubPress("y", viewer: viewer))
        await h.plugin.planesTask?.value
        let mpr = try XCTUnwrap(h.context.stubMPRWindows.last), source = try XCTUnwrap(h.context.stubViewers.last)
        mpr.stubShift(to: IsiXVector3(x: -35, y: 10, z: -21))
        h.desk.requests = []
        h.desk.pointed = nil
        h.advance(5)
        XCTAssertTrue(h.context.stubPress("y", viewer: source))
        XCTAssertEqual(h.desk.requests, [.showSeries([flair])])
        XCTAssertEqual(try viewer.geometry().imagePosition.z, -21, accuracy: 2.5)
        XCTAssertEqual(try source.geometry().imagePosition.z, -21, accuracy: 1.25)
        XCTAssertEqual(h.context.stubMPRWindows.count, 1, "o MPR continua aberto, atrás")
        // Y em outro ponto traz o mesmo MPR, com a cruz ali.
        h.desk.requests = []
        h.desk.pointed = PointedImage(place: flair, pixel: IsiXPixelPoint(x: 30, y: 12))
        h.advance(5)
        XCTAssertTrue(h.context.stubPress("y", viewer: viewer))
        await h.plugin.planesTask?.value
        XCTAssertEqual(h.desk.requests, [.showPlanes(today)])
        XCTAssertEqual(h.context.stubMPRWindows.count, 1)
        XCTAssertLessThan(distance(mpr.stubSnapshot.cross, try point(viewer, 30, 12)), 0.01)
    }

    /// Com o MPR em um monitor e a série no outro, Y sobre a série leva a cruz ao ponto novo, e não de volta.
    @MainActor func testPointingAtASeriesBesideTheMPRMovesTheCross() async throws {
        let h = try Harness(), viewer = try open(h, "h-t1")
        try viewer.setCurrentSlice(40)
        for (x, y) in [(12.0, 20.0), (30.0, 25.0)] {
            h.desk.requests = []
            h.advance(5)
            h.desk.pointed = PointedImage(place: today, pixel: IsiXPixelPoint(x: x, y: y))
            XCTAssertTrue(h.context.stubPress("y", viewer: viewer))
            await h.plugin.planesTask?.value
            XCTAssertEqual(h.desk.requests, [.showPlanes(today)])
            XCTAssertLessThan(distance(h.context.stubMPRWindows.last?.stubSnapshot.cross, try point(viewer, x, y)), 0.01)
        }
        XCTAssertEqual(h.context.stubMPRWindows.count, 1)
    }

    /// Com imagens em dois monitores, a série apontada continua à vista ao lado do MPR: Y outra vez no mesmo ponto é a volta.
    @MainActor func testTheSamePointAgainGoesBackToTheSeries() async throws {
        let h = try Harness(), viewer = try open(h, "h-t1")
        func press() async -> [SilentDesk.Request] {
            h.advance(5)
            h.desk.requests = []
            XCTAssertTrue(h.context.stubPress("y", viewer: viewer))
            await h.plugin.planesTask?.value
            return h.desk.requests
        }
        try viewer.setCurrentSlice(40)
        h.desk.pointed = PointedImage(place: today, pixel: IsiXPixelPoint(x: 12, y: 20))
        var done = await press()
        XCTAssertEqual(done, [.showPlanes(today)])
        done = await press()
        XCTAssertEqual(done, [.showSeries([today])])
        done = await press()
        XCTAssertEqual(done, [.showPlanes(today)])
        // A roda passou o corte embaixo do ponteiro parado: é outro ponto.
        try viewer.setCurrentSlice(44)
        done = await press()
        XCTAssertEqual(done, [.showPlanes(today)])
        XCTAssertLessThan(distance(h.context.stubMPRWindows.last?.stubSnapshot.cross, try point(viewer, 12, 20)), 0.01)
    }

    /// Com o ponteiro fora das imagens (no painel, no laudo), a cruz vai para o meio do corte da série ativa.
    @MainActor func testOutsideTheImagesTheMiddleOfTheSliceIsUsed() async throws {
        for pointer in [nil, IsiXPixelPoint(x: -8, y: 20), IsiXPixelPoint(x: 20, y: 60)] {
            let h = try Harness(), viewer = try open(h, "h-t1")
            try viewer.setCurrentSlice(33)
            h.desk.pointed = pointer.map { PointedImage(place: today, pixel: $0) }
            XCTAssertTrue(h.context.stubPress("y", viewer: viewer))
            await h.plugin.planesTask?.value
            XCTAssertLessThan(distance(h.context.stubMPRWindows.last?.stubSnapshot.cross, try point(viewer, 20.5, 23.5)), 0.01)
            XCTAssertTrue(try XCTUnwrap(h.presenter.shown.last).text.contains("meio do corte"))
        }
    }

    /// Com a comparação na tela, os dois MPR abrem de uma vez, e Y vai e volta entre eles e as séries.
    @MainActor func testOnTheComparisonBothMPROpen() async throws {
        let h = try Harness(), viewer = try open(h, "h-t1")
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        await h.plugin.levelTask?.value
        let prior = try XCTUnwrap(h.context.stubViewers.last)
        h.advance(5)
        h.desk.requests = []
        try viewer.setCurrentSlice(40)
        h.desk.pointed = PointedImage(place: today, pixel: IsiXPixelPoint(x: 12, y: 20))
        XCTAssertTrue(h.context.stubPress("y", viewer: viewer))
        await h.plugin.planesTask?.value
        await h.plugin.levelTask?.value
        XCTAssertEqual(h.desk.requests, [.showPlanes(today), .lock, .openPlanes(before), .pairPlanes(today, before)])
        let other = try XCTUnwrap(h.context.stubMPRWindows.last), own = try XCTUnwrap(h.context.stubMPRWindows.first), spot = try point(viewer, 12, 20)
        XCTAssertLessThan(distance(other.stubSnapshot.cross, PlanesExam.place.apply(spot)), 0.5)
        // De volta às duas séries, cada uma no corte da cruz.
        h.desk.requests = []
        h.advance(5)
        h.desk.pointed = nil
        own.stubShift(to: IsiXVector3(x: -35, y: 10, z: 20))
        XCTAssertTrue(h.context.stubDeliverMPR())
        await h.plugin.planes?.settled()
        XCTAssertTrue(h.context.stubPress("y", viewer: viewer))
        XCTAssertEqual(h.desk.requests, [.showSeries([today, before])])
        XCTAssertEqual(try viewer.geometry().imagePosition.z, 20, accuracy: 1.25)
        XCTAssertEqual(try prior.geometry().imagePosition.z, PlanesExam.place.apply(Vec3(x: -35, y: 10, z: 20)).z, accuracy: 1.25)
        XCTAssertNotNil(h.plugin.planes)
        // E de novo aos mesmos dois MPR, com a cruz no que se aponta agora, no exame antigo.
        h.desk.requests = []
        h.desk.isReconstructionInFront = false
        h.advance(5)
        h.desk.pointed = PointedImage(place: before, pixel: IsiXPixelPoint(x: 15, y: 30))
        XCTAssertTrue(h.context.stubPress("y", viewer: prior))
        await h.plugin.planesTask?.value
        XCTAssertEqual(h.desk.requests, [.pairPlanes(today, before)])
        XCTAssertEqual(h.context.stubMPRWindows.count, 2)
        XCTAssertTrue(h.context.stubDeliverMPR())
        await h.plugin.planes?.settled()
        XCTAssertLessThan(distance(own.stubSnapshot.cross, PlanesExam.place.inverse.apply(try point(prior, 15, 30))), 0.5)
    }

    /// ⌘→ nas duas séries, com os dois MPR atrás delas: o IsiX os deixa abertos, sem série. Fecham, e Y abre outros dois na volta.
    @MainActor func testAnotherSequenceClosesTheMPRBehindTheSeries() async throws {
        let h = try Harness(), viewer = try open(h, "h-t1")
        PlanesExam.looseOnSwap(h)
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        await h.plugin.levelTask?.value
        func pressY(at point: IsiXPixelPoint?) async {
            h.advance(5)
            h.desk.pointed = point.map { PointedImage(place: today, pixel: $0) }
            XCTAssertTrue(h.context.stubPress("y", viewer: viewer))
            await h.plugin.planesTask?.value
            await h.plugin.levelTask?.value
        }
        await pressY(at: IsiXPixelPoint(x: 12, y: 20))
        XCTAssertEqual(h.context.stubMPRWindows.count, 2)
        h.desk.isReconstructionInFront = true
        await pressY(at: nil)
        h.desk.isReconstructionInFront = false
        h.desk.seriesKeys?(1)
        await h.plugin.levelTask?.value
        XCTAssertEqual(h.plugin.pairShown?.current.series, "h-flair")
        XCTAssertEqual(h.context.stubMPRWindows.count, 0)
        XCTAssertNil(h.plugin.planes)
        h.desk.seriesKeys?(-1)
        await h.plugin.levelTask?.value
        XCTAssertEqual(h.plugin.pairShown?.current.series, "h-t1")
        h.desk.requests = []
        await pressY(at: IsiXPixelPoint(x: 12, y: 20))
        XCTAssertEqual(h.desk.requests, [.showPlanes(today), .lock, .openPlanes(before), .pairPlanes(today, before)])
        XCTAssertEqual(h.context.stubMPRWindows.count, 2)
    }

    /// Com imagens em dois monitores, o MPR pode ficar à vista enquanto a série dele dá lugar a outra. Ele fica, como o IsiX quer, mas fecha com o
    /// exame: o paciente seguinte não pode abrir ao lado do MPR deste.
    @MainActor func testTheMPRThatLostItsSeriesClosesWithTheExam() async throws {
        let h = try Harness(), viewer = try open(h, "h-t1")
        PlanesExam.looseOnSwap(h)
        XCTAssertTrue(h.context.stubPress("y", viewer: viewer))
        await h.plugin.planesTask?.value
        h.desk.isReconstructionInFront = true
        XCTAssertTrue(h.desk.swap(today, to: "h-dwi"))
        XCTAssertEqual(h.context.stubMPRWindows.map(\.stubIsLost), [true])
        // As linhas desenhadas nele, o IsiX não informa mais: o aviso diz, em vez de medir só o que há nas séries.
        let notice = try h.problem(Palette.measure, viewer: viewer)
        XCTAssertTrue(notice.contains("deu lugar a outra") && notice.contains("Y"), notice)
        h.context.stubClose(viewer)
        XCTAssertEqual(h.context.stubMPRWindows.count, 0)
    }

    /// O par na tela é o do FLAIR, e o MPR que se abriu é do T1: U compara o T1, sem um primeiro U só para desfazer o outro par.
    @MainActor func testUFromTheMPROfAnotherSeriesComparesThatSeries() async throws {
        let h = try Harness(), viewer = try open(h, "h-flair"), volume = try XCTUnwrap(try h.context.stubDatabase.openViewer(forSeries: "h-t1"))
        h.desk.onClose = { [weak h] studies in
            h?.context.stubViewers.removeAll { studies.contains($0.stubSeries.studyInstanceUID ?? "") }
            // Ao fechar o exame anterior, as séries passam para a frente do MPR.
            h?.desk.isReconstructionInFront = false
        }
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        await h.plugin.levelTask?.value
        XCTAssertEqual(h.plugin.pairShown?.current, flair)
        h.advance(5)
        h.desk.requests = []
        h.context.stubOpenMPR(PlanesExam.window(of: volume, cross: IsiXVector3(x: -35, y: 10, z: 20)))
        h.desk.isReconstructionInFront = true
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        await h.plugin.levelTask?.value
        XCTAssertEqual(h.desk.requests, [.close(["antes"]), .restore, .keep, .pair(today, before), .lock, .openPlanes(before), .pairPlanes(today, before)])
        XCTAssertEqual(h.plugin.pairShown?.current, today)
    }

    /// Com a janela dividida em vários cortes, vale o que está embaixo do ponteiro.
    @MainActor func testInATiledWindowThePointedSliceIsUsed() async throws {
        let h = try Harness(), viewer = try open(h, "h-t1")
        try viewer.setCurrentSlice(20)
        h.desk.pointed = PointedImage(place: today, slice: 44, pixel: IsiXPixelPoint(x: 12, y: 20))
        XCTAssertTrue(h.context.stubPress("y", viewer: viewer))
        await h.plugin.planesTask?.value
        let spot = Vec3(try viewer.geometry(slice: 44).patientPoint(of: IsiXPixelPoint(x: 12, y: 20)))
        XCTAssertLessThan(distance(h.context.stubMPRWindows.last?.stubSnapshot.cross, spot), 0.01)
    }

    /// O kit não entrega as teclas do MPR: as letras valem ali pelo monitor do complemento, e os números e as ferramentas continuam do IsiX.
    /// O painel fixo estreita a área das imagens, e elas se arrumam de novo: por trás do MPR, que continua na frente.
    @MainActor func testThePanelOpensBesideTheMPR() async throws {
        let h = try Harness()
        _ = try PlanesExam.openToday(h)
        h.plugin.matchVolumes = PlanesExam.fit
        h.desk.sourceInFront = today
        h.presenter.panelFrame = CGRect(x: 1588, y: 500, width: 316, height: 500)
        let key = try XCTUnwrap(h.desk.reconstructionKeys), n = KeyPress(characters: "n", keyCode: 45)
        h.desk.requests = []
        XCTAssertTrue(key(n))
        XCTAssertTrue(key(n))
        XCTAssertTrue(h.presenter.isPanelVisible)
        XCTAssertEqual(h.desk.requests, [.tile, .planesOverSeries])
        // Com os MPR dos dois exames, eles dividem o que sobrou do monitor.
        XCTAssertTrue(key(KeyPress(characters: "u", keyCode: 32)))
        await h.plugin.levelTask?.value
        h.desk.requests = []
        h.presenter.panelFrame = CGRect(x: 0, y: 500, width: 316, height: 500)
        h.plugin.makeRoomForPanel()
        XCTAssertEqual(h.desk.requests, [.pair(today, before), .planesOverSeries, .pairPlanes(today, before)])
        // Com as séries na frente, nada passa por cima delas.
        h.desk.isReconstructionInFront = false
        h.desk.sourceInFront = nil
        h.desk.requests = []
        h.presenter.panelFrame = CGRect(x: 1588, y: 500, width: 316, height: 500)
        h.plugin.makeRoomForPanel()
        XCTAssertEqual(h.desk.requests, [.pair(today, before)])
    }

    @MainActor func testTheLettersWorkInTheMPRToo() async throws {
        let h = try Harness(), (viewer, _) = try PlanesExam.openToday(h)
        h.plugin.matchVolumes = PlanesExam.fit
        h.desk.sourceInFront = today
        // Há outro exame na frente das séries: a tecla fala do exame do MPR.
        h.context.stubDatabase.stubSeries.append(IsiXSeries(stubUID: "x-t1", studyUID: "outro", description: "T1", modality: "MR", number: 1, imageCount: 30))
        _ = try h.context.stubDatabase.openViewer(forSeries: "x-t1")
        let key = try XCTUnwrap(h.desk.reconstructionKeys)
        for (letter, code) in [("1", 18), ("w", 13), ("t", 17)] as [(String, UInt16)] { XCTAssertFalse(key(KeyPress(characters: letter, keyCode: code)), letter) }
        h.desk.requests = []
        XCTAssertTrue(key(KeyPress(characters: "u", keyCode: 32)))
        await h.plugin.levelTask?.value
        XCTAssertEqual(h.desk.requests, [.keep, .pair(today, before), .lock, .openPlanes(before), .pairPlanes(today, before)])
        // N e a letra, como sobre uma série.
        h.advance(5)
        XCTAssertTrue(key(KeyPress(characters: "n", keyCode: 45)))
        XCTAssertTrue(key(KeyPress(characters: "t", keyCode: 17)))
        XCTAssertTrue(h.presenter.copied.last?.isEmpty == false, "a técnica do exame")
        h.desk.requests = []
        h.advance(5)
        XCTAssertTrue(key(KeyPress(characters: "y", keyCode: 16)))
        XCTAssertEqual(h.desk.requests, [.showSeries([today, before])])
        XCTAssertFalse(h.desk.isReconstructionInFront)
        // A mesma tecla, ainda segurada, agora chega à série: não abre o MPR de novo.
        h.desk.requests = []
        h.plugin.isRepeatedKey = { true }
        XCTAssertTrue(h.context.stubPress("y", code: 16, viewer: viewer))
        XCTAssertTrue(key(KeyPress(characters: "y", keyCode: 16)))
        await h.plugin.planesTask?.value
        XCTAssertEqual(h.desk.requests, [])
    }

    /// Com o FLAIR dos dois exames na tela e os dois MPR do T1 atrás, Y volta do MPR que está na frente, e não do par.
    @MainActor func testFromAThirdMPRItGoesBackToItsSeries() async throws {
        let h = try Harness(), viewer = try open(h, "h-t1")
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        await h.plugin.levelTask?.value
        h.desk.pointed = PointedImage(place: today, pixel: IsiXPixelPoint(x: 12, y: 20))
        h.advance(5)
        XCTAssertTrue(h.context.stubPress("y", viewer: viewer))
        await h.plugin.planesTask?.value
        await h.plugin.levelTask?.value
        let series = try XCTUnwrap(try h.context.stubDatabase.openViewer(forSeries: "h-flair"))
        h.context.stubOpenMPR(PlanesExam.window(of: series, cross: IsiXVector3(x: 0, y: 0, z: 0)))
        h.desk.sourceInFront = flair
        h.desk.pointed = nil
        h.desk.requests = []
        h.advance(5)
        XCTAssertTrue(h.context.stubPress("y", viewer: series))
        XCTAssertEqual(h.desk.requests, [.showSeries([flair])])
    }
}
