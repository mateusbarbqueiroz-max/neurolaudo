import XCTest
@testable import NeuroLaudo

/// O encaixe de dois volumes do mesmo paciente, com a cabeça de mentira de `HeadPhantom`.
final class RigidMatchTests: XCTestCase {
    private let still = RigidMove.shift(Vec3(x: 0, y: 0, z: 0), to: Vec3(x: 0, y: 0, z: 0))

    private func axial(_ place: RigidMove, lesion: Bool = false, slices: ClosedRange<Double> = -96...84, gain: Float = 1) -> CoarseVolume? {
        HeadPhantom(place: place, hasLesion: lesion, gain: gain).volume(.axial(slices))
    }

    private func sagittal(_ place: RigidMove) -> CoarseVolume? { HeadPhantom(place: place).volume(.sagittal) }

    /// A maior distância, em pontos da cabeça, entre aonde `fit` leva e aonde deveria levar.
    private func error(_ fit: RigidFit?, _ truth: RigidMove) -> Double {
        guard let fit else { return .infinity }
        let points = [(0, 0, 0), (60, 0, 0), (-60, 0, 0), (0, 80, 0), (0, -80, 0), (0, 0, 65), (0, 0, -40)].map { Vec3(x: $0.0, y: $0.1, z: $0.2) }
        return points.map { (fit.move.apply($0) - truth.apply($0)).length }.max() ?? .infinity
    }

    private func moved(_ degrees: Vec3, _ shift: Vec3) -> RigidMove { still.moved(turn: degrees * (.pi / 180), shift: shift) }

    func testTheSameHeadInAnotherPlaceIsFoundWithinOneMillimetre() throws {
        let place = moved(Vec3(x: 12, y: -3, z: 5), Vec3(x: 8, y: -14, z: 31))
        let current = try XCTUnwrap(axial(still, lesion: true)), prior = try XCTUnwrap(axial(place, gain: 1.7))
        let fit = RigidMatch.fit(from: current, to: prior)
        XCTAssertLessThan(error(fit, place), 1)
        XCTAssertEqual(fit?.isCertain(), true)
    }

    func testAnAxialFitsASagittal() throws {
        let place = moved(Vec3(x: -9, y: 2, z: -4), Vec3(x: -6, y: 10, z: -12))
        let fit = RigidMatch.fit(from: try XCTUnwrap(axial(still)), to: try XCTUnwrap(sagittal(place)))
        XCTAssertLessThan(error(fit, place), 1)
        XCTAssertEqual(fit?.isCertain(), true)
    }

    /// Fora do círculo da imagem, alguns tomógrafos preenchem com -2048, bem abaixo do ar. A borda do círculo é igual nos dois exames e não pode
    /// prender a cabeça.
    func testTheCircleOfACTDoesNotHoldTheHead() throws {
        for (degrees, shift) in [(Vec3(x: 3, y: 1, z: -2), Vec3(x: 4, y: -6, z: 9)), (Vec3(x: -2, y: 0, z: 3), Vec3(x: -3, y: 8, z: -4))] {
            let place = moved(degrees, shift)
            func scan(_ place: RigidMove) -> CoarseVolume? { HeadPhantom(place: place, isCT: true).volume(.axial()) }
            let fit = RigidMatch.fit(from: try XCTUnwrap(scan(still)), to: try XCTUnwrap(scan(place)))
            XCTAssertLessThan(error(fit, place), 1)
            XCTAssertGreaterThan(fit?.agreement ?? 0, 0.9)
        }
    }

    /// Uma angio-RM é um bloco; a do outro exame pode cobrir a cabeça inteira.
    func testABlockFitsTheWholeHead() throws {
        let place = moved(Vec3(x: 6, y: 0, z: 3), Vec3(x: 3, y: 5, z: -18))
        let fit = RigidMatch.fit(from: try XCTUnwrap(axial(still)), to: try XCTUnwrap(axial(place, slices: -60...25)))
        XCTAssertLessThan(error(fit, place), 1.5)
        XCTAssertEqual(fit?.isCertain(), true)
    }

    /// Com o gantry inclinado, cada corte anda no plano da imagem: o passo não é perpendicular a ele.
    func testTheStepMayLeaveThePlaneOfTheSlices() throws {
        let angle = 18 * Double.pi / 180, down = Vec3(x: 0, y: 5 * cos(angle), z: 5 * sin(angle))
        let box = HeadPhantom.Box(size: (42, 48, 36), origin: Vec3(x: -102, y: -110, z: -130), along: Vec3(x: 5, y: 0, z: 0), down: down, step: Vec3(x: 0, y: 0, z: 5))
        let tilted = try XCTUnwrap(HeadPhantom(place: still).volume(box))
        let fit = RigidMatch.fit(from: try XCTUnwrap(axial(still)), to: tilted)
        XCTAssertLessThan(error(fit, still), 1)
    }

    func testAnotherThingIsNotCertain() throws {
        var noise = try XCTUnwrap(axial(still)), seed: UInt64 = 7
        for i in noise.values.indices {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            noise.values[i] = Float(seed >> 40) / Float(1 << 24) * 600
        }
        XCTAssertNotEqual(RigidMatch.fit(from: try XCTUnwrap(axial(still)), to: noise)?.isCertain(), true)
    }

    /// O pescoço dobra: cada parte foi para um lugar, e um encaixe só não serve para as duas, por mais parecidos que os exames fiquem.
    func testWhatBendsIsNotCertain() throws {
        var bent = try XCTUnwrap(axial(still))
        let other = try XCTUnwrap(axial(moved(Vec3(x: 24, y: 0, z: 0), Vec3(x: 12, y: 15, z: 0)))), half = bent.values.count / 2
        bent.values.replaceSubrange(half..., with: other.values[half...])
        let fit = try XCTUnwrap(RigidMatch.fit(from: try XCTUnwrap(axial(still)), to: bent))
        XCTAssertFalse(fit.isCertain(), "confirmado em \(fit.agreement)")
    }

    /// Com contraste em um dos exames e sem ele no outro, cada pedaço da cabeça se parece menos, mesmo no lugar certo: o limite é menor.
    func testTheLimitBetweenT1WithAndWithoutContrast() {
        func fit(_ agreement: Double) -> RigidFit { RigidFit(move: still, score: 0.6, agreement: agreement) }
        XCTAssertEqual([0.52, 0.57, 0.65].map { fit($0).isCertain() }, [false, false, true])
        XCTAssertEqual([0.52, 0.57, 0.65].map { fit($0).isCertain(isMixed: true) }, [false, true, true])
    }

    func testThereAndBack() {
        let move = moved(Vec3(x: 20, y: -7, z: 11), Vec3(x: 4, y: 5, z: -6)), p = Vec3(x: 12, y: -30, z: 44)
        XCTAssertLessThan((move.inverse.apply(move.apply(p)) - p).length, 1e-9)
        XCTAssertEqual(moved(Vec3(x: 0, y: 30, z: 0), Vec3(x: 0, y: 0, z: 0)).degrees, 30, accuracy: 1e-6)
    }

    // MARK: a série como volume

    private func planes(_ count: Int, every gap: Double, _ change: (Int, inout Vec3, inout Vec3) -> Void = { _, _, _ in }) -> SlicePlanes {
        var planes = SlicePlanes(centers: [], normals: [])
        for slice in 0..<count {
            // De cima para baixo, como vêm muitas séries.
            var center = Vec3(x: 3, y: -8, z: 120 - gap * Double(slice)), normal = Vec3(x: 0, y: 0, z: 1)
            change(slice, &center, &normal)
            planes.centers.append(center)
            planes.normals.append(normal)
        }
        return planes
    }

    func testAThinRegularSeriesIsAVolumeInSpatialOrder() throws {
        let volume = try XCTUnwrap(planes(160, every: 1).volume(pixel: 1))
        XCTAssertEqual(volume.slices.first, 159)
        XCTAssertEqual(volume.step.z, 1, accuracy: 1e-9)
        XCTAssertEqual(volume.slices.count, 160)
    }

    /// Nestas, o IsiX faz uma pergunta antes de abrir o MPR ou mostra um que não serve.
    func testWhatIsNotAVolume() {
        XCTAssertNil(planes(30, every: 5).volume(pixel: 0.5), "cortes de 5 mm")
        XCTAssertNil(planes(20, every: 1).volume(pixel: 1), "2 cm de altura")
        XCTAssertNil(planes(160, every: 1) { slice, center, _ in if slice > 80 { center.z -= 1 } }.volume(pixel: 1), "falta um corte")
        XCTAssertNil(planes(160, every: 1) { slice, center, _ in center.z = 120 - Double(slice / 2) }.volume(pixel: 1), "cada corte duas vezes")
        XCTAssertNil(planes(160, every: 1) { slice, center, _ in center.y += 1.2 * Double(slice) }.volume(pixel: 0.5), "50 graus: isso não é o gantry")
        XCTAssertNil(planes(60, every: 1) { slice, _, normal in if slice > 30 { normal = Vec3(x: 0, y: 0.1, z: 0.995) } }.volume(pixel: 1), "dois blocos")
    }

    /// Com o gantry inclinado, cada corte anda no plano da imagem. É um volume, mas o IsiX só o mostra direito depois de corrigir a inclinação.
    func testATiltedGantryIsAVolumeThatIsNotStraight() throws {
        let straight = try XCTUnwrap(planes(160, every: 1).volume(pixel: 1))
        XCTAssertTrue(straight.isStraight)
        let tilted = try XCTUnwrap(planes(160, every: 1) { slice, center, _ in center.y += 0.364 * Double(slice) }.volume(pixel: 0.5))
        XCTAssertEqual(tilted.tilt, 20, accuracy: 0.1)
        XCTAssertFalse(tilted.isStraight)
    }

    /// O encaixe vale também para um volume feito com o gantry inclinado.
    func testATiltedVolumeMatchesTheStraightOne() throws {
        let tilted = try XCTUnwrap(HeadPhantom().volume(.tilted(20))), other = try XCTUnwrap(HeadPhantom(place: PlanesExam.place, gain: 1.4).volume(.axial(-80...130, every: 2.5)))
        let fit = try XCTUnwrap(RigidMatch.fit(from: tilted, to: other))
        XCTAssertTrue(fit.isCertain())
        for point in [Vec3(x: 60, y: 0, z: 0), Vec3(x: -60, y: 20, z: 30), Vec3(x: 0, y: -80, z: 10), Vec3(x: 0, y: 30, z: -60)] {
            XCTAssertLessThan((fit.move.apply(point) - PlanesExam.place.apply(point)).length, 1.5)
        }
    }

    /// A imagem de referência da GE vem antes dos cortes, em outro plano; as posições do DICOM têm poucas casas.
    func testTheReferenceImageAndRoundingDoNotMatter() throws {
        let volume = try XCTUnwrap(planes(161, every: 0.8) { slice, center, normal in
            if slice == 0 { center = Vec3(x: 0, y: 0, z: 0); normal = Vec3(x: 1, y: 0, z: 0) }
            center = Vec3(x: center.x, y: center.y, z: (center.z * 100).rounded() / 100)
        }.volume(pixel: 0.5))
        XCTAssertEqual(volume.slices.count, 160)
        XCTAssertFalse(volume.slices.contains(0))
    }

    // MARK: os planos dos dois MPR

    private func pose(_ cross: Vec3, _ turn: RigidMove, order: [Int] = [0, 1, 2]) -> PlanePose {
        let sets = [(Vec3(x: 0, y: 1, z: 0), Vec3(x: 0, y: 0, z: -1)), (Vec3(x: 1, y: 0, z: 0), Vec3(x: 0, y: 1, z: 0)), (Vec3(x: 1, y: 0, z: 0), Vec3(x: 0, y: 0, z: -1))]
        return PlanePose(cross: cross, rows: order.map { turn.turn(sets[$0].0) }, columns: order.map { turn.turn(sets[$0].1) })
    }

    func testTheOtherWindowOnlyMovesWhenTheAnglesAreRight() throws {
        let move = moved(Vec3(x: 10, y: 0, z: 0), Vec3(x: 1, y: 2, z: 3)), own = pose(Vec3(x: 5, y: 6, z: 7), still)
        let other = pose(Vec3(x: 0, y: 0, z: 0), move), link = try XCTUnwrap(PlaneLink(other, to: own, by: move))
        let order = try XCTUnwrap(link.order(for: other, toFollow: own, by: move))
        XCTAssertNil(order.row)
        XCTAssertLessThan((order.cross - move.apply(Vec3(x: 5, y: 6, z: 7))).length, 1e-9)
    }

    func testTheOtherWindowTurnsToTheSameAnglesInTheHead() throws {
        let move = moved(Vec3(x: 10, y: -4, z: 3), Vec3(x: 1, y: 2, z: 3)), own = pose(Vec3(x: 5, y: 6, z: 7), moved(Vec3(x: 0, y: 0, z: 15), Vec3(x: 0, y: 0, z: 0)))
        let other = pose(Vec3(x: 0, y: 0, z: 0), still), link = try XCTUnwrap(PlaneLink(other, to: own, by: move))
        let after = other.following(try XCTUnwrap(link.order(for: other, toFollow: own, by: move)))
        for plane in 0..<3 {
            XCTAssertLessThan((after.rows[plane] - move.turn(own.rows[plane])).length, 1e-6)
            XCTAssertLessThan((after.columns[plane] - move.turn(own.columns[plane])).length, 1e-6)
        }
        XCTAssertNil(link.order(for: after, toFollow: own, by: move), "já está no lugar")
        XCTAssertNil(link.reversed.order(for: own, toFollow: after, by: move.inverse), "e o primeiro não tem por que seguir o segundo")
    }

    /// Ao girar as linhas em um plano, a imagem dele fica parada e os outros dois se inclinam, por vezes muito de uma vez.
    func testTiltingTwoPlanesTiltsThemInTheOtherExam() throws {
        let move = moved(Vec3(x: 10, y: -4, z: 3), Vec3(x: 1, y: 2, z: 3)), origin = Vec3(x: 0, y: 0, z: 0)
        var own = pose(origin, still), other = pose(origin, still), link = try XCTUnwrap(PlaneLink(other, to: own, by: move))
        for degrees in [0.0, 12, 75, 160] {
            // O terceiro plano é o coronal: a imagem dele não gira.
            let tilted = pose(origin, moved(Vec3(x: 0, y: degrees, z: 0), origin))
            own.rows = [tilted.rows[0], tilted.rows[1], own.rows[2]]
            own.columns = [tilted.columns[0], tilted.columns[1], own.columns[2]]
            other = other.following(try XCTUnwrap(link.order(for: other, toFollow: own, by: move)))
            for (theirs, ours) in zip(other.normals, own.normals) { XCTAssertGreaterThan(theirs.dot(move.turn(ours)), 0.999999, "\(degrees) graus") }
        }
        // A imagem do coronal girou com os cortes: volta a ficar como a do outro, 160 graus para trás.
        own.scales = [0.5, 0.5, 0.5]
        other.scales = [0.5, 0.25, 0.5]
        let looks = link.looks(of: other, like: own, by: move)
        XCTAssertEqual(looks.map(\.plane), [1, 2])
        XCTAssertEqual(looks.map(\.zoom), [0.5, 1])
        XCTAssertEqual(looks[0].degrees, 0)
        XCTAssertEqual(abs(looks[1].degrees), 160, accuracy: 0.01)
        link = link.reversed
        XCTAssertNil(link.order(for: own, toFollow: other, by: move.inverse))
    }

    /// Quem já tinha girado muito o MPR antes de pedir o anterior vê cada corte no mesmo quadro.
    func testALargeTiltBeforeKeepsEachPlaneInItsPane() throws {
        let origin = Vec3(x: 0, y: 0, z: 0), tilted = pose(origin, moved(Vec3(x: 0, y: 60, z: 0), origin)), other = pose(origin, still)
        var own = other
        own.rows = [tilted.rows[0], tilted.rows[1], own.rows[2]]
        own.columns = [tilted.columns[0], tilted.columns[1], own.columns[2]]
        let link = try XCTUnwrap(PlaneLink(other, to: own, by: still))
        let after = other.following(try XCTUnwrap(link.order(for: other, toFollow: own, by: still)))
        for plane in 0..<2 {
            XCTAssertLessThan((after.rows[plane] - own.rows[plane]).length, 1e-6)
            XCTAssertLessThan((after.columns[plane] - own.columns[plane]).length, 1e-6)
        }
    }

    /// A série do outro exame foi feita em outro plano, e o IsiX põe o axial em outro quadro: os três planos são os mesmos, cada um no quadro dele.
    func testSeriesInDifferentPlanesShowTheSameThreePlanes() throws {
        let move = moved(Vec3(x: 8, y: 0, z: 0), Vec3(x: 0, y: 0, z: 0)), own = pose(Vec3(x: 0, y: 0, z: 0), moved(Vec3(x: 5, y: 0, z: 0), Vec3(x: 0, y: 0, z: 0)))
        let other = pose(Vec3(x: 0, y: 0, z: 0), still, order: [1, 0, 2]), link = try XCTUnwrap(PlaneLink(other, to: own, by: move))
        let after = other.following(try XCTUnwrap(link.order(for: other, toFollow: own, by: move)))
        for (theirs, ours) in [(0, 1), (1, 0), (2, 2)] {
            let a = after.rows[theirs].cross(after.columns[theirs]), b = move.turn(own.rows[ours].cross(own.columns[ours]))
            XCTAssertGreaterThan(abs(a.dot(b)), 0.99999)
            XCTAssertGreaterThan(after.rows[theirs].dot(other.rows[theirs]), 0.9, "a imagem não vira de ponta-cabeça")
        }
    }
}
