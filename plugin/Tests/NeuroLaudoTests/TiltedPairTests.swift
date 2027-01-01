import XCTest
import IsiXPluginKit
@testable import NeuroLaudo

/// U em uma lombar com o axial em blocos: o exame anterior fica no mesmo disco, embora os blocos dele tenham outra inclinação.
final class TiltedPairTests: XCTestCase {
    /// Meio dos discos de L5-S1 a L1-L2, em mm (y para trás, z para cima).
    private static let discs: [(y: Double, z: Double)] = [(14, -72), (4, -36), (0, 0), (-2, 36), (0, 72)]
    private static let steps = [-7.5, -2.5, 2.5, 7.5], side = 64, spacing = 3.2

    /// Uma barriga de mentira: psoas que engrossa para baixo, rins em cima, ilíacos e sacro embaixo.
    private static func tissue(_ x: Double, _ y: Double, _ z: Double) -> Float {
        guard (x / 170) * (x / 170) + (y / 110) * (y / 110) < 1 else { return 0 }
        func isIn(_ cx: Double, _ cy: Double, _ cz: Double, _ rx: Double, _ ry: Double, _ rz: Double) -> Bool {
            let a = (abs(x) - cx) / rx, b = (y - cy) / ry, c = (z - cz) / rz
            return a * a + b * b + c * c < 1
        }
        if abs(x) < 22, (-30...0).contains(y) { return (z + 180 + 4.5).truncatingRemainder(dividingBy: 36) < 9 ? 60 : 140 }
        if z < -78, abs(x) < 55, (-25...12).contains(y) { return 140 }
        if z < -25, abs(abs(x) - (62 + (z + 25) * 0.15)) < 7, (-40...30).contains(y) { return 30 }
        if isIn(55, -5, 60, 22, 22, 50) { return 190 }
        let psoas = 16 - z / 9
        if (abs(x) - 38) * (abs(x) - 38) + (y + 8) * (y + 8) < psoas * psoas { return 150 }
        return 100
    }

    /// `tilts`: a inclinação de cada bloco, em graus. `table`: onde a mesa deixou o paciente. `aim`: quanto o meio da imagem está atrás do disco.
    @MainActor private static func axial(_ tilts: [Double], table: Vec3, aim: Double, isFromTheTop: Bool = false) throws -> IsiXViewer {
        var slices: [(geometry: IsiXImageGeometry, pixels: IsiXPixelData)] = []
        for (disc, tilt) in zip(discs, tilts) {
            let angle = tilt * .pi / 180, behind = Vec3(x: 0, y: cos(angle), z: sin(angle)), up = Vec3(x: 0, y: -sin(angle), z: cos(angle))
            for step in steps {
                let center = Vec3(x: 0, y: disc.y, z: disc.z) + up * step + behind * aim
                let corner = center + (behind + Vec3(x: 1, y: 0, z: 0)) * (-Double(side) / 2 * spacing)
                var samples: [Float] = []
                for row in 0..<side {
                    for column in 0..<side {
                        let point = corner + behind * (Double(row) * spacing) + Vec3(x: 1, y: 0, z: 0) * (Double(column) * spacing)
                        samples.append(tissue(point.x, point.y, point.z))
                    }
                }
                let position = corner + table
                let geometry = IsiXImageGeometry(columns: side, rows: side, columnSpacing: spacing, rowSpacing: spacing,
                                                 imagePosition: IsiXVector3(x: position.x, y: position.y, z: position.z), rowDirection: IsiXVector3(x: 1, y: 0, z: 0),
                                                 columnDirection: IsiXVector3(x: behind.x, y: behind.y, z: behind.z), sliceThickness: 4, sliceInterval: 5, sliceLocation: position.z)
                slices.append((geometry, .float32(try IsiXPixelBuffer(width: side, height: side, samples: samples))))
            }
        }
        if isFromTheTop { slices.reverse() }
        let series = IsiXSeriesSummary(stubSliceCount: slices.count, studyInstanceUID: "e", seriesInstanceUID: "s", seriesDescription: "t2_tse_tra", modality: "MR")
        let viewer = IsiXViewer(stubSeries: series, geometry: slices[0].geometry)
        viewer.stubSlices = slices
        return viewer
    }

    /// De quantos cortes o exame anterior erra em cada um dos 20 do atual.
    @MainActor private static func misses(_ now: IsiXViewer, _ before: IsiXViewer, isReversed: Bool = false) async throws -> [Int] {
        var found: [Int] = []
        for slice in 0..<20 {
            try now.setCurrentSlice(slice)
            let level = await CompareCommand.align(before, to: now).level
            XCTAssertEqual(level, .matched)
            found.append(try before.currentPosition().slice - (isReversed ? 19 - slice : slice))
        }
        return found
    }

    func testSameDiscWithOtherTilts() async throws {
        let now = try await Self.axial([32, 23, 14, 5, -4], table: Vec3(x: 0, y: 0, z: 0), aim: 25)
        let before = try await Self.axial([25, 18, 14, 9, 2], table: Vec3(x: 4, y: 6, z: -30), aim: 17)
        let misses = try await Self.misses(now, before)
        XCTAssertEqual(misses, [Int](repeating: 0, count: 20))
    }

    /// Um exame numerado de baixo para cima e o outro ao contrário: o primeiro corte de um está a 36 graus do primeiro do outro.
    func testExamNumberedTheOtherWay() async throws {
        let now = try await Self.axial([32, 23, 14, 5, -4], table: Vec3(x: 0, y: 0, z: 0), aim: 25)
        let before = try await Self.axial([30, 24, 12, 6, -2], table: Vec3(x: 0, y: 0, z: 22), aim: 22, isFromTheTop: true)
        let misses = try await Self.misses(now, before, isReversed: true)
        XCTAssertEqual(misses, [Int](repeating: 0, count: 20))
    }

    // MARK: um exame em blocos e o outro em uma pilha reta

    /// Uma pilha reta, de 5 em 5 mm, com o meio da imagem `front` mm na frente da coluna.
    private static func straight(_ heights: ClosedRange<Double>, front: Double, table: Vec3) -> SlicePlanes {
        let all = Array(stride(from: heights.lowerBound, through: heights.upperBound, by: 5))
        return SlicePlanes(centers: all.map { Vec3(x: 0, y: -front, z: $0) + table }, normals: all.map { _ in Vec3(x: 0, y: 0, z: 1) })
    }

    private static func blocks(_ tilts: [Double], table: Vec3) -> SlicePlanes {
        var planes = SlicePlanes(centers: [], normals: [])
        for (disc, tilt) in zip(discs, tilts) {
            let angle = tilt * .pi / 180, up = Vec3(x: 0, y: -sin(angle), z: cos(angle))
            for step in steps {
                planes.centers.append(Vec3(x: 0, y: disc.y, z: disc.z) + up * step + table)
                planes.normals.append(up)
            }
        }
        return planes
    }

    /// O meio da pilha reta está longe da coluna: a altura dele, na direção dos blocos, é a de outro lugar.
    func testBlocksAndAStraightStack() throws {
        let table = Vec3(x: 3, y: 12, z: 41), zero = Vec3(x: 0, y: 0, z: 0)
        let blocks = Self.blocks([32, 23, 14, 5, -4], table: zero), stack = Self.straight(-95...90, front: 45, table: table)
        let pairs = try XCTUnwrap(blocks.pairs(with: stack, shift: table))
        for slice in blocks.centers.indices {
            let twin = try XCTUnwrap(pairs.prior[slice], "corte \(slice)")
            XCTAssertEqual(stack.centers[twin].z - table.z, blocks.centers[slice].z, accuracy: 2.6, "corte \(slice)")
        }
        // O contrário: o corte reto que passa em um disco leva ao meio do bloco dele; entre dois blocos, sem par.
        for (index, disc) in Self.discs.enumerated() {
            let slice = try XCTUnwrap(stack.centers.indices.min { abs(stack.centers[$0].z - table.z - disc.z) < abs(stack.centers[$1].z - table.z - disc.z) })
            let twin = try XCTUnwrap(pairs.current[slice], "disco \(index)")
            XCTAssertTrue([4 * index + 1, 4 * index + 2].contains(twin), "disco \(index): \(twin)")
        }
        XCTAssertNil(pairs.current[stack.centers.count - 1].flatMap { $0 < 16 ? $0 : nil }, "acima de L1-L2, nunca o bloco de outro disco")
        // Visto do outro exame, é o mesmo par.
        let other = try XCTUnwrap(stack.pairs(with: blocks, shift: table * -1))
        XCTAssertEqual(other.prior, pairs.current)
        XCTAssertEqual(other.current, pairs.prior)
        // Dois exames do mesmo tipo seguem como antes.
        XCTAssertNil(stack.pairs(with: stack, shift: zero))
        XCTAssertNil(blocks.pairs(with: blocks, shift: zero))
    }

    /// U com o atual em blocos e o anterior reto: o nível é o do disco, e o aviso diz "no mesmo nível".
    func testLevelWithAStraightPrior() async throws { try await Self.levelWithAStraightPrior() }

    @MainActor private static func levelWithAStraightPrior() async throws {
        let table = Vec3(x: 3, y: 12, z: 41), now = try axial([32, 23, 14, 5, -4], table: Vec3(x: 0, y: 0, z: 0), aim: 0)
        let planes = straight(-95...90, front: 45, table: table), before = try axial([0, 0, 0, 0, 0], table: table, aim: 0)
        before.stubSlices = planes.centers.map { center in
            var geometry = before.stubSlices[0].geometry
            geometry.imagePosition = IsiXVector3(x: center.x - Double(side) / 2 * spacing, y: center.y - Double(side) / 2 * spacing, z: center.z)
            return (geometry, before.stubSlices[0].pixels)
        }
        before.stubSeries.sliceCount = before.stubSlices.count
        let spine = SpineShift.Answer.found(SpineShift.Found(shift: table, trust: .certain))
        for (index, disc) in discs.enumerated() {
            try now.setCurrentSlice(4 * index + 1)
            let (level, twins) = await CompareCommand.align(before, to: now, spine: spine)
            XCTAssertEqual(level, .matched)
            XCTAssertNotNil(twins, "rolar um leva o outro ao mesmo disco")
            XCTAssertEqual(planes.centers[try before.currentPosition().slice].z - table.z, disc.z - 2.5, accuracy: 3.2, "disco \(index)")
        }
    }

    // MARK: rolar o par

    /// A trava do IsiX mantém uma distância fixa, que só serve para um disco. Com o par na tela, rolar um dos dois leva o outro ao mesmo disco.
    func testScrollingThePairStaysOnTheSameDisc() async throws { try await Self.scrollThePair() }

    @MainActor private static func scrollThePair() async throws {
        let h = try Harness(), day = 86_400.0
        h.settings.set(false, forKey: AutoOpen.settingsKey)
        h.context.stubDatabase.stubStudies = [("hoje", 700.0), ("antes", 300.0)].map {
            IsiXStudy(stubUID: $0.0, patientID: "P1", studyDescription: "RM COLUNA LOMBAR", studyDate: Date(timeIntervalSince1970: $0.1 * day), modalities: ["MR"])
        }
        h.context.stubDatabase.stubSeries = ["hoje", "antes"].map {
            IsiXSeries(stubUID: $0 + "-ax", studyUID: $0, description: "t2_tse_tra", modality: "MR", number: 5, imageCount: 20)
        }
        let current = try XCTUnwrap(try h.context.stubDatabase.openViewer(forSeries: "hoje-ax"))
        XCTAssertTrue(h.context.stubPress("u", viewer: current))
        let prior = try XCTUnwrap(h.context.stubViewers.last)
        let now = try axial([32, 23, 14, 5, -4], table: Vec3(x: 0, y: 0, z: 0), aim: 25)
        let before = try axial([25, 18, 14, 9, 2], table: Vec3(x: 4, y: 6, z: -30), aim: 17, isFromTheTop: true)
        current.stubSeries.sliceCount = 20
        current.stubSlices = now.stubSlices
        prior.stubSeries.sliceCount = 20
        prior.stubSlices = before.stubSlices
        func scroll(_ viewer: IsiXViewer, to slice: Int) {
            h.context.stubEmit(.sliceChanged(viewer.id, IsiXSlicePosition(slice: slice, phase: 0)), kind: .sliceChanged)
        }
        await h.plugin.levelTask?.value
        XCTAssertTrue(h.desk.isLocked)
        XCTAssertEqual(h.desk.together, [], "alinhar não é rolar")
        for slice in 0..<20 { scroll(current, to: slice) }
        XCTAssertEqual(h.desk.together, (0..<20).map { ["hoje-ax": $0, "antes-ax": 19 - $0] })
        h.desk.together = []
        scroll(prior, to: 6)                                    // rolando o anterior, é o atual que segue
        XCTAssertEqual(h.desk.together, [["antes-ax": 6, "hoje-ax": 13]])
        // O usuário soltou a trava e acertou o nível por conta própria: travada de novo, vale a distância dele.
        h.desk.isLocked = false
        scroll(prior, to: 7)
        h.desk.isLocked = true
        h.desk.together = []
        scroll(prior, to: 8)
        XCTAssertEqual(h.desk.together, [])
        XCTAssertNil(h.plugin.pairShown?.twins)
    }

    // MARK: os blocos

    /// Atrás, os blocos de L5-S1 e L4-L5 se cruzam: vale o de inclinação parecida, e não o corte do vizinho que passa mais perto.
    func testCrossingBlocksAreToldApartByTheTilt() {
        func planes(_ blocks: [(z: Double, tilt: Double)]) -> SlicePlanes {
            var made = SlicePlanes(centers: [], normals: [])
            for block in blocks {
                let angle = block.tilt * .pi / 180, up = Vec3(x: 0, y: -sin(angle), z: cos(angle))
                for step in Self.steps {
                    made.centers.append(Vec3(x: 0, y: 0, z: block.z) + up * step)
                    made.normals.append(up)
                }
            }
            return made
        }
        let old = planes([(z: 0, tilt: 32), (z: 14, tilt: 12)]), new = planes([(z: 1.5, tilt: 27), (z: 12, tilt: 14)])
        XCTAssertEqual(old.centers.indices.map { new.slice(through: old.centers[$0], like: old.normals[$0]) ?? -1 }, [0, 1, 2, 3, 4, 5, 6, 7])
    }

    /// Cortes paralelos nestas alturas, com esta inclinação.
    private func planes(_ parts: [(heights: [Double], tilt: Double)]) -> SlicePlanes {
        var planes = SlicePlanes(centers: [], normals: [])
        for part in parts {
            let angle = part.tilt * .pi / 180
            for height in part.heights {
                planes.centers.append(Vec3(x: 0, y: 0, z: height))
                planes.normals.append(Vec3(x: 0, y: -sin(angle), z: cos(angle)))
            }
        }
        return planes
    }

    private let up = Vec3(x: 0, y: 0, z: 1)

    func testOneStackIsNotInBlocks() {
        let stack = planes([((0..<30).map { Double($0) * 5 }, 12)])
        XCTAssertEqual(stack.blocks.map(\.slices), [Array(0..<30)])
        XCTAssertEqual(stack.twins(in: stack, direction: up, offset: 0), [:])
    }

    /// Discos com a mesma inclinação ficam em blocos separados pelo vão, mesmo com os cortes fora de ordem ou repetidos.
    func testParallelBlocksAreToldApartByTheGap() {
        let stack = planes([([40, 0, 45, 5, 50, 10], 0), ([90, 95, 95, 100], 8)])
        XCTAssertEqual(stack.blocks.map(\.slices), [[1, 3, 5], [0, 2, 4], [6, 7, 8, 9]])
    }

    func testBlocksOfOtherSizes() {
        let now = planes([([-10, -5, 0, 5, 10], 20), ([26, 31, 36, 41, 46], 10), ([62, 67, 72, 77, 82], 0)])
        let before = planes([([21, 25, 29], 18), ([57, 61, 65], 11)])                    // só os dois discos de baixo, 25 mm acima
        XCTAssertEqual(now.twins(in: before, direction: up, offset: 25), [0: 0, 1: 0, 2: 1, 3: 2, 4: 2, 5: 3, 6: 3, 7: 4, 8: 5, 9: 5],
                       "o exame anterior não cobriu o terceiro disco")
        XCTAssertEqual(before.twins(in: now, direction: up, offset: -25), [0: 1, 1: 2, 2: 3, 3: 6, 4: 7, 5: 8])
        // Um bloco comprido, de dois discos, não está centrado em nenhum.
        let long = planes([((0..<9).map { 20 + Double($0) * 5 }, 15), ([80, 85, 90], 0)])
        XCTAssertNil(now.twins(in: long, direction: up, offset: 25)[2])
    }

    /// O MIP que gira em torno da cabeça: todas as imagens têm o mesmo meio, e a de mesmo ângulo é a que serve.
    func testTurningMIPIsMatchedByItsAngle() throws {
        func turning(from start: Double, table: Double) -> SlicePlanes {
            let angles = (0..<18).map { (start + Double($0) * 10) * .pi / 180 }
            return SlicePlanes(centers: angles.map { _ in Vec3(x: 0, y: 0, z: table) }, normals: angles.map { Vec3(x: sin($0), y: cos($0), z: 0) })
        }
        let now = turning(from: 0, table: 0), before = turning(from: 20, table: -40)
        let twins = now.twins(in: before, direction: try XCTUnwrap(now.direction), offset: 0)
        XCTAssertEqual([2, 9, 17].map { twins[$0] }, [0, 7, 15])
    }
}
