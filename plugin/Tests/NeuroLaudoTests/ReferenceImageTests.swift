import XCTest
import IsiXPluginKit
@testable import NeuroLaudo

/// As reformatações da GE, de TC e de RM, trazem antes dos cortes uma imagem de referência em outro plano. Ela não é um corte da série.
final class ReferenceImageTests: XCTestCase {
    /// Uma pilha axial reta, de 5 em 5 mm.
    private static func straight(reference: Bool = false) -> SlicePlanes {
        let all = Array(stride(from: -95.0, through: 90, by: 5))
        var planes = SlicePlanes(centers: all.map { Vec3(x: 2, y: -20, z: $0) }, normals: all.map { _ in Vec3(x: 0, y: 0, z: 1) })
        if reference {
            planes.centers.insert(Vec3(x: 0, y: -20, z: 0), at: 0)
            planes.normals.insert(Vec3(x: 1, y: 0, z: 0), at: 0)
        }
        return planes
    }

    /// Três blocos de quatro cortes, cada um na inclinação do seu disco.
    private static func blocks(reference: Bool = false) -> SlicePlanes {
        var planes = SlicePlanes(centers: [], normals: [])
        for (height, tilt) in [(-72.0, 32.0), (-36.0, 20.0), (0.0, 5.0)] {
            let angle = tilt * .pi / 180, up = Vec3(x: 0, y: -sin(angle), z: cos(angle))
            for step in [-7.5, -2.5, 2.5, 7.5] {
                planes.centers.append(Vec3(x: 0, y: 0, z: height) + up * step)
                planes.normals.append(up)
            }
        }
        if reference {
            planes.centers.insert(Vec3(x: 0, y: 0, z: -36), at: 0)
            planes.normals.insert(Vec3(x: 1, y: 0, z: 0), at: 0)
        }
        return planes
    }

    private let zero = Vec3(x: 0, y: 0, z: 0)

    /// Ela passa pela linha média: está a 0 mm do meio de todos os axiais, e cada um deles a teria por par.
    func testNoSliceIsPairedWithTheReference() throws {
        let plain = try XCTUnwrap(Self.blocks().pairs(with: Self.straight(), shift: zero))
        let prior = try XCTUnwrap(Self.blocks().pairs(with: Self.straight(reference: true), shift: zero))
        XCTAssertEqual(prior.prior, plain.prior.mapValues { $0 + 1 })
        XCTAssertEqual(prior.current, Dictionary(uniqueKeysWithValues: plain.current.map { ($0 + 1, $1) }))
        let current = try XCTUnwrap(Self.blocks(reference: true).pairs(with: Self.straight(), shift: zero))
        XCTAssertEqual(current.prior, Dictionary(uniqueKeysWithValues: plain.prior.map { ($0 + 1, $1) }))
        XCTAssertEqual(current.current, plain.current.mapValues { $0 + 1 })
    }

    func testAStraightStackIsStillStraight() {
        XCTAssertNil(Self.straight(reference: true).pairs(with: Self.straight(), shift: zero))
        XCTAssertEqual(Self.straight(reference: true).blocks.map(\.slices), [Array(1...38)])
        XCTAssertEqual(Self.straight(reference: true).direction, Vec3(x: 0, y: 0, z: 1))
    }

    /// Com um sagital na linha média, um axial reformatado abria na imagem de referência dele, que passa pelo mesmo lugar.
    func testTheReferenceIsNotThePlaceOfASagittalSlice() {
        let axial = Self.straight(reference: true)
        XCTAssertNil(axial.slice(through: Vec3(x: 2, y: 0, z: 0), like: Vec3(x: 1, y: 0, z: 0)))
        XCTAssertEqual(axial.slice(through: Vec3(x: 0, y: 0, z: -90), like: Vec3(x: 0, y: 0, z: 1)), 2)
    }

    /// Um localizador em três planos e um MIP que gira não têm uma pilha: nada fica de fora.
    func testSeriesInManyPlanesKeepAllImages() {
        let axes = [Vec3(x: 1, y: 0, z: 0), Vec3(x: 0, y: 1, z: 0), Vec3(x: 0, y: 0, z: 1)], localizer = axes.flatMap { [$0, $0, $0] }
        XCTAssertEqual(SlicePlanes(centers: localizer.map { _ in zero }, normals: localizer).stack, Array(0..<9))
        let views = (0..<36).map { Vec3(x: sin(Double($0) * .pi / 36), y: cos(Double($0) * .pi / 36), z: 0) }
        XCTAssertEqual(SlicePlanes(centers: views.map { _ in zero }, normals: views).stack, Array(0..<36))
    }

    /// O corte mais perto do nível procurado seria ela, bem no meio do volume.
    func testThePriorNeverShowsTheReference() async throws {
        for (today, before) in [(false, true), (true, true), (true, false)] {
            let now = try await TiltedHeadTests.axial(gantry: 0, table: -900, reference: today)
            let prior = try await TiltedHeadTests.axial(gantry: 0, table: -935, reference: before)
            for slice in [6, 13, 20] {
                try await now.setCurrentSlice(slice + (today ? 1 : 0))
                let level = await CompareCommand.align(prior, to: now).level
                XCTAssertEqual(level, .matched)
                let found = try await prior.currentPosition().slice
                XCTAssertEqual(found, slice + (before ? 1 : 0), "corte \(slice), referência hoje: \(today), antes: \(before)")
            }
        }
    }

    /// A janela da GE abre na imagem de referência. U ali leva os dois exames ao meio dos cortes: a trava do IsiX precisa de dois cortes.
    func testFromTheReferenceBothExamsGoToTheMiddle() async throws {
        let now = try await TiltedHeadTests.axial(gantry: 0, table: -900, reference: true), prior = try await TiltedHeadTests.axial(gantry: 0, table: -935)
        try await now.setCurrentSlice(0)
        let level = await CompareCommand.align(prior, to: now).level
        XCTAssertEqual(level, .matched)
        let (here, there) = (try await now.currentPosition().slice, try await prior.currentPosition().slice)
        XCTAssertEqual([here, there], [14, 13])
    }

    // MARK: o volume para o motor

    /// O T1 em 3D reformatado no coronal, com uma sagital na frente, de outro tamanho de ponto.
    private static func volume(before: Int = 0, after: Int = 0) -> [SliceGeometry] {
        let odd = SliceGeometry(columns: 8, rows: 10, columnSpacing: 0.5, rowSpacing: 0.5, position: Vec3(x: 0, y: -40, z: 50),
                                rowDirection: Vec3(x: 0, y: 1, z: 0), columnDirection: Vec3(x: 0, y: 0, z: -1))
        let cuts = (0..<12).map { index in
            SliceGeometry(columns: 8, rows: 10, columnSpacing: 0.9, rowSpacing: 1.1, position: Vec3(x: -30, y: -40 + 1.2 * Double(index), z: 50),
                          rowDirection: Vec3(x: 1, y: 0, z: 0), columnDirection: Vec3(x: 0, y: 0, z: -1))
        }
        return [SliceGeometry](repeating: odd, count: before) + cuts + [SliceGeometry](repeating: odd, count: after)
    }

    func testTheVolumeLeavesTheReferenceOut() throws {
        let plain = try VolumeGrid.make(Self.volume()), first = try VolumeGrid.make(Self.volume(before: 1)), last = try VolumeGrid.make(Self.volume(after: 1))
        XCTAssertEqual(first.order, plain.order.map { $0 + 1 })
        XCTAssertEqual(last.order, plain.order)
        for grid in [first, last] {
            XCTAssertEqual([grid.columns, grid.rows, grid.slices], [8, 10, 12])
            XCTAssertEqual(grid.affine, plain.affine)
        }
    }

    func testAVolumeWithMoreThanOneOddImageIsRefused() {
        XCTAssertThrowsError(try VolumeGrid.make(Self.volume(before: 2)))
        XCTAssertThrowsError(try VolumeGrid.make(Self.volume(before: 1, after: 1)))
        XCTAssertThrowsError(try VolumeGrid.make([Self.volume(before: 1)[0], Self.volume()[0]]))
    }
}
