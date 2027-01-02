import XCTest
import IsiXPluginKit
@testable import NeuroLaudo

/// U com o MPR na frente: o MPR do exame anterior entra ao lado, e os dois andam juntos.
final class PairedPlanesTests: XCTestCase {
    private static let place = PlanesExam.place
    private static let fit = PlanesExam.fit

    @MainActor private func load(_ h: Harness) { PlanesExam.load(h) }
    @MainActor private func window(of viewer: IsiXViewer, cross: IsiXVector3) -> IsiXMPRWindow { PlanesExam.window(of: viewer, cross: cross) }
    @MainActor private func openToday(_ h: Harness, name: String = "RM ENCEFALO") throws -> (viewer: IsiXViewer, mpr: IsiXMPRWindow) {
        try PlanesExam.openToday(h, name: name)
    }

    @MainActor private func distance(_ a: IsiXVector3?, _ b: Vec3) -> Double { a.map { (Vec3($0) - b).length } ?? .infinity }

    private let today = SeriesPlace(study: "hoje", series: "h-t1"), before = SeriesPlace(study: "antes", series: "a-t1")

    @MainActor func testThePriorMPREntersAtTheSamePointAndAngle() async throws {
        let h = try Harness(), (viewer, mpr) = try openToday(h)
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        await h.plugin.levelTask?.value
        XCTAssertEqual(h.desk.requests, [.keep, .pair(today, before), .lock, .openPlanes(before), .pairPlanes(today, before)])
        let other = try XCTUnwrap(h.context.stubMPRWindows.last)
        XCTAssertFalse(other === mpr)
        let lesion = Vec3(x: -35, y: 10, z: 20)
        XCTAssertLessThan(distance(other.stubSnapshot.cross, Self.place.apply(lesion)), 1)
        // O plano axial do anterior tem a inclinação da cabeça naquele dia.
        let plane = other.stubSnapshot.planes[0].geometry, normal = Vec3(plane.rowDirection).cross(Vec3(plane.columnDirection))
        XCTAssertGreaterThan(normal.dot(Self.place.turn(Vec3(x: 0, y: 0, z: 1))), cos(0.5 * .pi / 180))
        let notice = try XCTUnwrap(h.presenter.shown.last)
        XCTAssertEqual(notice.title, "MPR dos dois exames")
        XCTAssertTrue(notice.text.contains("mesmo ponto"), notice.text)
        XCTAssertEqual(notice.copyText, "")
        XCTAssertEqual(mpr.stubDrives, 0, "o MPR que se lia não sai do lugar")
    }

    @MainActor func testMovingOneMovesTheOther() async throws {
        let h = try Harness(), (viewer, mpr) = try openToday(h)
        h.plugin.matchVolumes = Self.fit
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        await h.plugin.levelTask?.value
        let other = try XCTUnwrap(h.context.stubMPRWindows.last), planes = try XCTUnwrap(h.plugin.planes)
        // O IsiX não gira exatamente o que se pede: isso não pode fazer um empurrar o outro sem parar.
        other.stubSlack = 0.4
        mpr.stubSlack = 0.4
        XCTAssertTrue(h.context.stubDeliverMPR())
        await planes.settled()
        XCTAssertEqual(mpr.stubDrives, 0)
        mpr.stubShift(to: IsiXVector3(x: 14, y: -5, z: 12))
        XCTAssertTrue(h.context.stubDeliverMPR())
        await planes.settled()
        XCTAssertTrue(h.context.stubDeliverMPR())
        await planes.settled()
        XCTAssertLessThan(distance(other.stubSnapshot.cross, Self.place.apply(Vec3(x: 14, y: -5, z: 12))), 1)
        XCTAssertEqual(mpr.stubDrives, 0, "o eco do que o complemento fez não volta")
        // E do anterior para o atual.
        other.stubSlack = 0
        mpr.stubSlack = 0
        other.stubRotate(20)
        XCTAssertTrue(h.context.stubDeliverMPR())
        await planes.settled()
        XCTAssertTrue(h.context.stubDeliverMPR())
        await planes.settled()
        XCTAssertEqual(mpr.stubDrives, 1)
        let own = mpr.stubSnapshot.planes[2].geometry, prior = other.stubSnapshot.planes[2].geometry
        XCTAssertGreaterThan(planes.move.turn(Vec3(own.rowDirection)).dot(Vec3(prior.rowDirection)), cos(0.3 * .pi / 180))
        // Voltar exatamente ao lugar em que o complemento o tinha posto também é um movimento do usuário.
        let place = try XCTUnwrap(mpr.stubSnapshot.cross), there = try XCTUnwrap(other.stubSnapshot.cross)
        for point in [IsiXVector3(x: place.x + 30, y: place.y, z: place.z), place] {
            mpr.stubShift(to: point)
            XCTAssertTrue(h.context.stubDeliverMPR())
            await planes.settled()
            XCTAssertTrue(h.context.stubDeliverMPR())
            await planes.settled()
        }
        XCTAssertLessThan(distance(other.stubSnapshot.cross, Vec3(there)), 0.5)
    }

    /// Girar as linhas em um plano inclina os outros dois e deixa a imagem dele parada: o outro MPR se inclina junto, por muito que se gire.
    @MainActor func testTurningTheLinesInOnePlaneTurnsTheOtherMPR() async throws {
        let h = try Harness(), (viewer, mpr) = try openToday(h)
        h.plugin.matchVolumes = Self.fit
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        await h.plugin.levelTask?.value
        let other = try XCTUnwrap(h.context.stubMPRWindows.last), planes = try XCTUnwrap(h.plugin.planes)
        func normals(_ window: IsiXMPRWindow) -> [Vec3] {
            window.stubSnapshot.planes.map { Vec3($0.geometry.rowDirection).cross(Vec3($0.geometry.columnDirection)) }
        }
        for (leader, plane, degrees) in [(other, 1, 15.0), (mpr, 2, 70), (mpr, 0, -25), (other, 2, -80)] {
            leader.stubTurnLines(in: plane, degrees)
            for _ in 0..<2 {
                XCTAssertTrue(h.context.stubDeliverMPR())
                await planes.settled()
            }
            for (ours, theirs) in zip(normals(mpr), normals(other)) {
                XCTAssertGreaterThan(planes.move.turn(ours).dot(theirs), cos(0.3 * .pi / 180), "plano \(plane), \(degrees) graus")
            }
            // A imagem em que se giraram as linhas fica de pé nos dois.
            for (ours, theirs) in zip(mpr.stubSnapshot.planes, other.stubSnapshot.planes) {
                XCTAssertGreaterThan(planes.move.turn(Vec3(ours.geometry.rowDirection)).dot(Vec3(theirs.geometry.rowDirection)), cos(0.3 * .pi / 180),
                                     "imagem \(ours.index), \(degrees) graus")
            }
        }
        XCTAssertEqual([mpr.stubDrives, other.stubDrives], [2, 3], "um só movimento por vez; a primeira vez do anterior foi ao abrir")
    }

    /// Os dois mostram a cabeça do mesmo tamanho, e o zoom de um vale no outro. Mudar o tamanho de uma janela não é zoom.
    @MainActor func testBothShowTheHeadAtTheSameSize() async throws {
        let h = try Harness(), (viewer, mpr) = try openToday(h)
        h.plugin.matchVolumes = Self.fit
        // O quadro do anterior é mais estreito: a mesma imagem sairia menor nele.
        h.desk.screens[before] = PlanesOnScreen(window: [600, 800], widths: [320, 320, 320])
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        await h.plugin.levelTask?.value
        let other = try XCTUnwrap(h.context.stubMPRWindows.last), planes = try XCTUnwrap(h.plugin.planes)
        func scale(_ window: IsiXMPRWindow, _ place: SeriesPlace, _ plane: Int) throws -> Double {
            let shown = window.stubSnapshot.planes[plane].geometry, width = try XCTUnwrap(h.desk.screen(of: place)).widths[plane]
            return Double(shown.columns) * shown.columnSpacing / width
        }
        func settle() async {
            for _ in 0..<2 {
                XCTAssertTrue(h.context.stubDeliverMPR())
                await planes.settled()
            }
        }
        for plane in 0..<3 { XCTAssertEqual(try scale(other, before, plane), 0.5, accuracy: 0.005) }
        mpr.stubLook(0, zoom: 2)
        await settle()
        XCTAssertEqual(try scale(other, before, 0), 0.25, accuracy: 0.003)
        XCTAssertEqual(try scale(other, before, 1), 0.5, accuracy: 0.005)
        other.stubLook(1, zoom: 1.6)
        await settle()
        XCTAssertEqual(try scale(mpr, today, 1), 0.5 / 1.6, accuracy: 0.003)
        XCTAssertEqual(try scale(mpr, today, 0), 0.25, accuracy: 0.003)
        // O IsiX muda o tamanho da janela do atual, que não é a última em que se mexeu: ela se acerta, e a outra não muda.
        h.desk.requests = []
        h.desk.screens[today] = PlanesOnScreen(window: [800, 400], widths: [200, 200, 200])
        mpr.stubShift(to: try XCTUnwrap(mpr.stubSnapshot.cross))
        await settle()
        XCTAssertEqual(try scale(mpr, today, 0), 0.25, accuracy: 0.003)
        XCTAssertEqual(try scale(other, before, 0), 0.25, accuracy: 0.003)
        XCTAssertEqual(h.desk.requests, (0..<3).map { .changePlanes(today, .look(PlaneLook(plane: $0, degrees: 0, zoom: 2))) })
    }

    /// Um duplo clique enche a janela com um plano: a do outro exame faz o mesmo, e as duas imagens crescem juntas.
    @MainActor func testADoubleClickFillsBothWindowsWithTheSamePlane() async throws {
        let h = try Harness(), (viewer, mpr) = try openToday(h)
        h.plugin.matchVolumes = Self.fit
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        await h.plugin.levelTask?.value
        let other = try XCTUnwrap(h.context.stubMPRWindows.last), planes = try XCTUnwrap(h.plugin.planes)
        h.desk.requests = []
        func doubleClick(_ window: IsiXMPRWindow, _ place: SeriesPlace, _ plane: Int) async throws {
            h.desk.screens[place] = PlanesExam.filled(h.desk.screen(of: place), plane)
            window.stubShift(to: try XCTUnwrap(window.stubSnapshot.cross))
            for _ in 0..<2 {
                XCTAssertTrue(h.context.stubDeliverMPR())
                await planes.settled()
            }
        }
        try await doubleClick(mpr, today, 1)
        XCTAssertEqual(h.desk.requests, [.changePlanes(before, .fill(1))])
        XCTAssertEqual(h.desk.screen(of: before)?.widths, [0, 800, 0])
        // Rolar os cortes com a janela cheia continua valendo nos dois.
        let cross = try XCTUnwrap(mpr.stubSnapshot.cross)
        mpr.stubShift(to: IsiXVector3(x: cross.x, y: cross.y, z: cross.z + 12))
        for _ in 0..<2 {
            XCTAssertTrue(h.context.stubDeliverMPR())
            await planes.settled()
        }
        XCTAssertLessThan((planes.move.apply(Vec3(try XCTUnwrap(mpr.stubSnapshot.cross))) - Vec3(try XCTUnwrap(other.stubSnapshot.cross))).length, 0.2)
        // O segundo duplo clique vale também se é dado no outro exame.
        try await doubleClick(other, before, 1)
        XCTAssertEqual(h.desk.requests, [.changePlanes(before, .fill(1)), .changePlanes(today, .fill(1))])
        XCTAssertEqual(h.desk.screen(of: today)?.widths, [400, 400, 400])
    }

    /// A espessura do MIP é a mesma nos dois, desde que o par abre.
    @MainActor func testBothShowTheSameSlab() async throws {
        let h = try Harness(), (viewer, mpr) = try openToday(h)
        h.plugin.matchVolumes = Self.fit
        func screen(_ mode: Int, _ mm: Double) -> PlanesOnScreen { PlanesOnScreen(window: [800, 800], widths: [400, 400, 400], slab: PlaneSlab(mode: mode, mm: mm)) }
        h.desk.screens[today] = screen(1, 10)
        h.desk.screens[before] = screen(1, 1.6)
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        await h.plugin.levelTask?.value
        let other = try XCTUnwrap(h.context.stubMPRWindows.last), planes = try XCTUnwrap(h.plugin.planes)
        XCTAssertEqual(h.desk.screen(of: before)?.slab, PlaneSlab(mode: 1, mm: 10))
        func change(_ window: IsiXMPRWindow, _ place: SeriesPlace, _ mode: Int, _ mm: Double) async throws {
            h.desk.screens[place] = screen(mode, mm)
            window.stubShift(to: try XCTUnwrap(window.stubSnapshot.cross))
            for _ in 0..<2 {
                XCTAssertTrue(h.context.stubDeliverMPR())
                await planes.settled()
            }
        }
        try await change(other, before, 3, 5)
        XCTAssertEqual(h.desk.screen(of: today)?.slab, PlaneSlab(mode: 3, mm: 5))
        try await change(mpr, today, 1, 10)
        XCTAssertEqual(h.desk.screen(of: before)?.slab, PlaneSlab(mode: 1, mm: 10))
        // No modo de volume (VR) as cores e a janela são outras: cada um fica como está.
        h.desk.requests = []
        try await change(mpr, today, 0, 20)
        XCTAssertEqual(h.desk.requests, [])
    }


    @MainActor func testUAgainGoesBackToTheMPR() async throws {
        let h = try Harness(), (viewer, _) = try openToday(h)
        h.plugin.matchVolumes = Self.fit
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        await h.plugin.levelTask?.value
        h.desk.requests = []
        h.advance(5)
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        XCTAssertEqual(h.desk.requests, [.unpairPlanes, .close(["antes"]), .restore])
        XCTAssertNil(h.plugin.planes)
        XCTAssertNil(h.plugin.pairShown)
    }

    /// Fechar o MPR do anterior só acaba com o par de MPR: atrás dele continuam as duas séries.
    @MainActor func testClosingThePriorMPRLeavesTheSeries() async throws {
        let h = try Harness(), (viewer, mpr) = try openToday(h)
        h.plugin.matchVolumes = Self.fit
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        await h.plugin.levelTask?.value
        h.desk.requests = []
        h.context.stubCloseMPR(try XCTUnwrap(h.context.stubMPRWindows.last))
        XCTAssertNil(h.plugin.planes)
        XCTAssertEqual(h.desk.requests, [.unpairPlanes])
        XCTAssertNotNil(h.plugin.pairShown)
        mpr.stubShift(to: IsiXVector3(x: 0, y: 0, z: 0))
        XCTAssertTrue(h.context.stubDeliverMPR())
    }

    /// Cortes de 5 mm não dão MPR: fica a comparação das séries, e o aviso diz por quê.
    @MainActor func testWithoutAVolumeTheSeriesStay() async throws {
        let h = try Harness(), (viewer, _) = try openToday(h)
        h.context.stubDatabase.stubSeriesSlices["a-t1"] = try HeadPhantom(place: Self.place).slices(.axial())
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        await h.plugin.levelTask?.value
        XCTAssertFalse(h.desk.requests.contains(.openPlanes(before)))
        XCTAssertNil(h.plugin.planes)
        let text = try XCTUnwrap(h.presenter.shown.last).text
        XCTAssertTrue(text.contains("t1_mprage_tra") && text.contains("cortes finos"), text)
    }

    /// O anterior foi feito com o gantry inclinado: o IsiX pergunta se corrige. Sem a correção, o MPR dele fica torto e não pode acompanhar o outro.
    @MainActor func testATiltedPriorIsPairedOnlyWhenCorrected() async throws {
        for corrects in [true, false] {
            let h = try Harness(), (viewer, mpr) = try openToday(h)
            h.context.stubDatabase.stubSeriesSlices["a-t1"] = PlanesExam.tilted.before.made
            PlanesExam.answerTilt(h, corrects)
            XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
            await h.plugin.levelTask?.value
            XCTAssertTrue(h.desk.requests.contains(.openPlanes(before)))
            XCTAssertEqual(h.plugin.planes != nil, corrects)
            // O MPR torto, com a mesma série no nome, não fica por cima do de hoje.
            XCTAssertEqual(h.desk.requests.suffix(2), corrects ? [.openPlanes(before), .pairPlanes(today, before)]
                : [.showSeries([today, before]), .closePlanes(before)])
            XCTAssertEqual(h.context.stubMPRWindows.count, corrects ? 2 : 1)
            let notice = try XCTUnwrap(h.presenter.shown.last)
            if corrects {
                XCTAssertEqual(notice.title, "MPR dos dois exames")
                XCTAssertLessThan(distance(h.context.stubMPRWindows.last?.stubSnapshot.cross, Self.place.apply(Vec3(x: -35, y: 10, z: 20))), 1)
            } else {
                XCTAssertTrue(notice.text.contains("inclinação do gantry"), notice.text)
            }
            XCTAssertEqual(mpr.stubDrives, 0)
        }
    }

    /// O MPR do anterior já estava aberto, sem a correção, e continuaria torto depois dela: entra outro no lugar dele.
    @MainActor func testAnUncorrectedPriorMPRIsReplaced() async throws {
        let h = try Harness(), (viewer, _) = try openToday(h)
        h.context.stubDatabase.stubSeriesSlices["a-t1"] = PlanesExam.tilted.before.made
        let prior = try XCTUnwrap(try h.context.stubDatabase.openViewer(forSeries: "a-t1")), old = PlanesExam.window(of: prior, cross: IsiXVector3(x: 0, y: 0, z: 0))
        h.context.stubOpenMPR(old)
        h.desk.isReconstructionInFront = true
        PlanesExam.answerTilt(h, true)
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        await h.plugin.levelTask?.value
        XCTAssertEqual(h.desk.requests.suffix(3), [.closePlanes(before), .openPlanes(before), .pairPlanes(today, before)])
        XCTAssertFalse(h.context.stubMPRWindows.contains { $0.id == old.id })
        XCTAssertNotNil(h.plugin.planes)
    }

    /// O MPR que está aberto é que está torto: o do anterior não entra ao lado dele.
    @MainActor func testATiltedMPRIsNotPairedUntilYOpensAnother() async throws {
        let h = try Harness(), (viewer, old) = try openToday(h)
        viewer.stubSlices = PlanesExam.tilted.today.made
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        await h.plugin.levelTask?.value
        XCTAssertFalse(h.desk.requests.contains(.openPlanes(before)))
        XCTAssertNil(h.plugin.planes)
        let text = try XCTUnwrap(h.presenter.shown.last).text
        XCTAssertTrue(text.contains("inclinação do gantry") && text.contains("Aperte Y"), text)
        // Como diz o aviso: Y sobre a imagem, e «Sim».
        PlanesExam.answerTilt(h, true)
        h.desk.isReconstructionInFront = false
        h.desk.pointed = PointedImage(place: today, pixel: IsiXPixelPoint(x: 12, y: 20))
        h.advance(5)
        XCTAssertTrue(h.context.stubPress("y", viewer: viewer))
        await h.plugin.planesTask?.value
        await h.plugin.levelTask?.value
        XCTAssertNotNil(h.plugin.planes)
        XCTAssertFalse(h.context.stubMPRWindows.contains { $0.id == old.id })
        XCTAssertEqual(h.context.stubMPRWindows.count, 2)
    }

    // MARK: sem a mesma sequência em cortes finos no anterior

    /// Dá outro nome a uma série do banco, ou a acrescenta.
    @MainActor private func rename(_ h: Harness, _ uid: String, _ study: String, _ name: String, _ count: Int) {
        let database = h.context.stubDatabase
        let number = database.stubSeries.first { $0.seriesInstanceUID == uid }?.seriesNumber ?? 9
        database.stubSeries.removeAll { $0.seriesInstanceUID == uid }
        database.stubSeries.append(IsiXSeries(stubUID: uid, studyUID: study, description: name, modality: "MR", number: number, imageCount: count))
    }

    private static func agreeing(_ agreement: Double) -> @Sendable (CoarseVolume, CoarseVolume) -> RigidFit? {
        { _, _ in RigidFit(move: place, score: 0.6, agreement: agreement) }
    }

    /// Um T1 3D com contraste hoje e sem contraste antes: o MPR dele entra do mesmo jeito, e o aviso diz. O limite é o dessa mistura.
    @MainActor func testTheT1WithoutContrastAlsoEnters() async throws {
        for (agreement, series, opens) in [(0.57, "t1_mprage_tra_GD", true), (0.52, "t1_mprage_tra_GD", false), (0.57, "t1_mprage_tra", false)] {
            let h = try Harness(), (viewer, _) = try openToday(h), isMixed = series.hasSuffix("GD")
            rename(h, "h-t1", "hoje", series, 72)
            h.plugin.matchVolumes = Self.agreeing(agreement)
            XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
            await h.plugin.levelTask?.value
            XCTAssertEqual(h.desk.requests, [.keep, .pair(today, before), .lock] + (opens ? [.openPlanes(before), .pairPlanes(today, before)] : []), series)
            XCTAssertEqual(h.plugin.planes != nil, opens, series)
            let text = try XCTUnwrap(h.presenter.shown.last).text
            XCTAssertEqual(text.hasPrefix("O exame anterior não tem equivalente a «t1_mprage_tra_GD». "), isMixed, text)
            XCTAssertTrue(text.contains(opens ? "no mesmo ponto" : "segurança"), text)
            XCTAssertEqual(text.contains("» (ao que consta, sem contraste) de "), isMixed, text)
        }
    }

    /// Um realce só de um dos lados não pode parecer novo nem ter sumido: o aviso diz qual dos dois exames tem contraste.
    @MainActor func testTheNoticeTellsWhenOnlyThePriorHasContrast() async throws {
        let h = try Harness(), (viewer, _) = try openToday(h)
        rename(h, "h-t1", "hoje", "t1_mprage_tra", 72)
        rename(h, "a-t1", "antes", "Ax T1 BRAVO GD", 84)
        h.plugin.matchVolumes = Self.agreeing(0.7)
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        await h.plugin.levelTask?.value
        XCTAssertNotNil(h.plugin.planes)
        let text = try XCTUnwrap(h.presenter.shown.last).text
        XCTAssertTrue(text.contains("«Ax T1 BRAVO GD» (com contraste) de "), text)
    }

    /// O anterior tem o T1 com contraste em 5 mm e, em outro plano, o T1 3D sem contraste: para o MPR, serve o 3D. Se os dois não se encaixam, volta o
    /// de 5 mm, que se compara corte a corte.
    @MainActor func testTheThinSeriesEntersInsteadOfTheThickOne() async throws {
        for opens in [true, false] {
            let h = try Harness(), (viewer, _) = try openToday(h), thick = SeriesPlace(study: "antes", series: "a-gd")
            rename(h, "h-t1", "hoje", "t1_mprage_tra_GD", 72)
            rename(h, "a-t1", "antes", "Sag T1 BRAVO", 84)
            rename(h, "a-gd", "antes", "Ax T1 GD", 24)
            h.context.stubDatabase.stubSeriesSlices["a-gd"] = try HeadPhantom(place: Self.place).slices(.axial())
            PlanesExam.looseOnSwap(h)
            h.plugin.matchVolumes = Self.agreeing(opens ? 0.7 : 0.3)
            XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
            await h.plugin.levelTask?.value
            await h.plugin.levelTask?.value
            XCTAssertEqual(h.desk.requests, [.keep, .pair(today, before), .lock] + (opens ? [.openPlanes(before), .pairPlanes(today, before)] : [.swap(before, "a-gd"), .lock]))
            XCTAssertEqual(h.plugin.pairShown?.prior, opens ? before : thick)
            XCTAssertEqual(h.context.stubViewers.map(\.stubSeries.seriesInstanceUID), ["h-t1", opens ? "a-t1" : "a-gd"])
            let text = try XCTUnwrap(h.presenter.shown.last).text
            XCTAssertTrue(text.hasPrefix(opens ? "O exame anterior não tem equivalente a «t1_mprage_tra_GD» em cortes finos. " : "«Ax T1 GD» de "), text)
            XCTAssertTrue(text.contains(opens ? "no mesmo ponto" : "segurança"), text)
            // U de novo desfaz o que houver.
            h.advance(5)
            XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
            XCTAssertNil(h.plugin.pairShown)
        }
    }

    /// Sem nada parecido no mesmo plano, comparava-se outra sequência. Com o MPR na frente, entra o T1 3D que o anterior tem em outro plano.
    @MainActor func testTheThinSeriesEntersInsteadOfAnotherSequence() async throws {
        for opens in [true, false] {
            let h = try Harness(), (viewer, _) = try openToday(h)
            rename(h, "h-t1", "hoje", "t1_mprage_tra_GD", 72)
            rename(h, "a-t1", "antes", "Sag T1 BRAVO", 84)
            h.plugin.matchVolumes = Self.agreeing(opens ? 0.7 : 0.3)
            XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
            await h.plugin.levelTask?.value
            XCTAssertEqual(h.desk.requests, [.keep, .pair(today, before), .lock] + (opens ? [.openPlanes(before), .pairPlanes(today, before)] : []))
            XCTAssertEqual(h.plugin.pairShown?.prior, before)
        }
        // Das séries, como sempre: a primeira que os dois exames têm.
        let h = try Harness(), (viewer, _) = try openToday(h)
        rename(h, "h-t1", "hoje", "t1_mprage_tra_GD", 72)
        rename(h, "a-t1", "antes", "Sag T1 BRAVO", 84)
        h.desk.isReconstructionInFront = false
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        XCTAssertEqual(h.plugin.pairShown?.prior.series, "a-dwi")
    }

    /// Com a comparação do T1 de 5 mm já na tela, o MPR do de hoje traz o 3D do anterior; se não der, a de 5 mm volta e vem para a frente.
    @MainActor func testWithTheThickComparisonOnScreenTheThinSeriesEnters() async throws {
        for opens in [true, false] {
            let h = try Harness(), (viewer, mpr) = try openToday(h), thick = SeriesPlace(study: "antes", series: "a-gd")
            rename(h, "h-t1", "hoje", "t1_mprage_tra_GD", 72)
            rename(h, "a-t1", "antes", "Sag T1 BRAVO", 84)
            rename(h, "a-gd", "antes", "Ax T1 GD", 24)
            h.context.stubDatabase.stubSeriesSlices["a-gd"] = try HeadPhantom(place: Self.place).slices(.axial())
            PlanesExam.looseOnSwap(h)
            h.plugin.matchVolumes = Self.agreeing(opens ? 0.7 : 0.3)
            h.context.stubCloseMPR(mpr)
            h.desk.isReconstructionInFront = false
            XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
            await h.plugin.levelTask?.value
            XCTAssertEqual(h.plugin.pairShown?.prior, thick)
            h.advance(5)
            h.desk.requests = []
            h.context.stubOpenMPR(window(of: viewer, cross: IsiXVector3(x: -35, y: 10, z: 20)))
            h.desk.isReconstructionInFront = true
            XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
            await h.plugin.levelTask?.value
            await h.plugin.levelTask?.value
            XCTAssertEqual(h.desk.requests, [.swap(thick, "a-t1"), .lock] + (opens ? [.openPlanes(before), .pairPlanes(today, before)]
                : [.swap(before, "a-gd"), .pair(today, thick), .lock]))
            XCTAssertEqual(h.plugin.planes != nil, opens)
            XCTAssertEqual(h.plugin.pairShown?.prior, opens ? before : thick)
        }
    }

    /// Um encaixe de que se duvida não move o MPR de ninguém.
    @MainActor func testADoubtfulMatchDoesNotOpenIt() async throws {
        let h = try Harness(), (viewer, _) = try openToday(h)
        var seed: UInt64 = 3
        h.context.stubDatabase.stubSeriesSlices["a-t1"] = try PlanesExam.slices.before.map { slice in
            let noise = (0..<(42 * 48)).map { _ -> Float in
                seed = seed &* 6364136223846793005 &+ 1442695040888963407
                return Float(seed >> 40) / Float(1 << 24) * 600
            }
            return (slice.geometry, .float32(try IsiXPixelBuffer(width: 42, height: 48, samples: noise)))
        }
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        await h.plugin.levelTask?.value
        XCTAssertFalse(h.desk.requests.contains(.openPlanes(before)))
        let text = try XCTUnwrap(h.presenter.shown.last).text
        XCTAssertTrue(text.contains("segurança"), text)
    }

    /// A coluna dobra de um exame para o outro: ali o encaixe de um corpo só não vale, e nada se diz dele.
    @MainActor func testTheSpineIsComparedInTheSeries() async throws {
        let h = try Harness(), (viewer, _) = try openToday(h, name: "RM COLUNA CERVICAL")
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        await h.plugin.levelTask?.value
        XCTAssertFalse(h.desk.requests.contains(.openPlanes(before)))
        XCTAssertFalse(try XCTUnwrap(h.presenter.shown.last).text.contains("MPR"))
    }

    @MainActor func testFromTheSeriesNothingChanges() async throws {
        let h = try Harness(), (viewer, _) = try openToday(h)
        h.desk.isReconstructionInFront = false
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        await h.plugin.levelTask?.value
        XCTAssertEqual(h.desk.requests, [.keep, .pair(today, before), .lock])
        XCTAssertFalse(try XCTUnwrap(h.presenter.shown.last).text.contains("MPR"))
    }

    /// Com a mesa em outro lugar, a mesma lesão tem outras coordenadas: com os exames alinhados, a medida antiga dela entra na comparação, e a
    /// de outra lesão com o mesmo número, não.
    @MainActor func testASavedMarkIsComparedWhereTheLesionIs() async throws {
        for (far, isCompared) in [(90.0, true), (0.0, false)] {
            let h = try Harness(), (viewer, _) = try openToday(h)
            h.plugin.matchVolumes = { _, _ in
                RigidFit(move: .shift(Vec3(x: 0, y: 0, z: 0), to: Vec3(x: 0, y: 90, z: 0)), score: 0.9, agreement: 0.9)
            }
            XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
            await h.plugin.levelTask?.value
            XCTAssertNotNil(h.plugin.planes)
            let prior = try XCTUnwrap(h.context.stubViewers.last)
            for (window, y, size) in [(prior, 100 + far, 20.0), (viewer, 100, 26)] {
                let slice = try window.currentPosition().slice
                h.addLine(window, 100, y, 100 + size, y, slice: slice)
                h.addLine(window, 100 + size / 2, y - 9, 100 + size / 2, y + 9, slice: slice)
            }
            for index in prior.stubROIs.indices { prior.stubROIs[index].name = "Lesão 1" }
            // As séries, no outro monitor.
            h.desk.isReconstructionInFront = false
            XCTAssertTrue(h.context.stubPress("g", viewer: viewer))
            XCTAssertEqual(try XCTUnwrap(h.presenter.copied.last).contains("28/10/1970"), isCompared, "\(far): \(h.presenter.copied.last ?? "")")
        }
    }

    /// O MPR aberto com a comparação já na tela, de uma das duas séries: U põe o do outro exame ao lado, em vez de desfazer o par.
    @MainActor func testWithTheComparisonOnScreenUAddsTheOtherMPR() async throws {
        for (source, missing) in [("h-t1", before), ("a-t1", today)] {
            let h = try Harness(), (viewer, mpr) = try openToday(h)
            h.plugin.matchVolumes = Self.fit
            h.context.stubCloseMPR(mpr)
            h.desk.isReconstructionInFront = false
            XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
            await h.plugin.levelTask?.value
            XCTAssertEqual(h.desk.requests, [.keep, .pair(today, before), .lock])
            h.advance(5)
            h.desk.requests = []
            let front = try XCTUnwrap(h.context.stubViewers.first { $0.stubSeries.seriesInstanceUID == source })
            h.context.stubOpenMPR(window(of: front, cross: IsiXVector3(x: -35, y: 10, z: 20)))
            h.desk.isReconstructionInFront = true
            XCTAssertTrue(h.context.stubPress("u", viewer: front))
            await h.plugin.levelTask?.value
            XCTAssertEqual(h.desk.requests, [.lock, .openPlanes(missing), .pairPlanes(today, before)], source)
            XCTAssertNotNil(h.plugin.planes)
            h.advance(5)
            h.desk.requests = []
            XCTAssertTrue(h.context.stubPress("u", viewer: front))
            XCTAssertEqual(h.desk.requests, [.unpairPlanes, .close(["antes"]), .restore], source)
        }
    }

    /// Se o outro MPR não pode abrir, a comparação das séries, que estava atrás, vem para a frente; U de novo a desfaz.
    @MainActor func testWithTheComparisonOnScreenAndNoVolumeTheSeriesComeForward() async throws {
        let h = try Harness(), (viewer, mpr) = try openToday(h)
        h.context.stubDatabase.stubSeriesSlices["a-t1"] = try HeadPhantom(place: Self.place).slices(.axial())
        h.context.stubCloseMPR(mpr)
        h.desk.isReconstructionInFront = false
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        await h.plugin.levelTask?.value
        h.advance(5)
        h.desk.requests = []
        h.context.stubOpenMPR(window(of: viewer, cross: IsiXVector3(x: -35, y: 10, z: 20)))
        h.desk.isReconstructionInFront = true
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        await h.plugin.levelTask?.value
        XCTAssertEqual(h.desk.requests, [.lock, .pair(today, before)])
        XCTAssertTrue(try XCTUnwrap(h.presenter.shown.last).text.contains("cortes finos"))
        h.advance(5)
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        XCTAssertNil(h.plugin.pairShown)
    }

    /// Fechado pelo usuário, o MPR do outro exame não volta com U: U desfaz a comparação.
    @MainActor func testUAfterClosingTheOtherMPREndsTheComparison() async throws {
        let h = try Harness(), (viewer, _) = try openToday(h)
        h.plugin.matchVolumes = Self.fit
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        await h.plugin.levelTask?.value
        h.context.stubCloseMPR(try XCTUnwrap(h.context.stubMPRWindows.last))
        h.advance(5)
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        XCTAssertNil(h.plugin.pairShown)
    }

    /// Quem está na frente é o MPR do exame antigo: entra o do atual, à esquerda.
    @MainActor func testFromThePriorMPRTheCurrentOneEnters() async throws {
        let h = try Harness()
        load(h)
        let viewer = try XCTUnwrap(try h.context.stubDatabase.openViewer(forSeries: "a-t1")), point = Self.place.apply(Vec3(x: -35, y: 10, z: 20))
        let mpr = window(of: viewer, cross: IsiXVector3(x: point.x, y: point.y, z: point.z))
        h.context.stubOpenMPR(mpr)
        h.desk.isReconstructionInFront = true
        h.desk.onOpenPlanes = { [weak h] place in
            guard let h, let source = h.context.stubViewers.first(where: { $0.stubSeries.seriesInstanceUID == place.series }) else { return false }
            h.context.stubOpenMPR(self.window(of: source, cross: IsiXVector3(x: 0, y: 0, z: 0)))
            return true
        }
        h.plugin.matchVolumes = Self.fit
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        await h.plugin.levelTask?.value
        XCTAssertEqual(h.desk.requests.suffix(2), [.openPlanes(today), .pairPlanes(today, before)])
        XCTAssertLessThan(distance(h.context.stubMPRWindows.last?.stubSnapshot.cross, Vec3(x: -35, y: 10, z: 20)), 1)
        XCTAssertEqual(mpr.stubDrives, 0)
    }
}
