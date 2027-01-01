import XCTest
import IsiXPluginKit
@testable import NeuroLaudo

/// U em uma TC de crânio com o gantry inclinado hoje e reto no exame anterior: o nível é o do meio da imagem, e o aviso diz que há inclinação.
final class TiltedHeadTests: XCTestCase {
    private static let side = 64, spacing = 3.6

    /// Uma cabeça de mentira em UH (y para trás, z para cima): testa alta, occipital baixo, seios, órbitas, cerebelo e ventrículos.
    private static func tissue(_ x: Double, _ y: Double, _ z: Double) -> Float {
        let across = (x / 70) * (x / 70)
        let front: Double = across + pow((y + 25) / 62, 2) + pow((z - 20) / 70, 2)
        let back: Double = across + pow((y - 30) / 60, 2) + pow((z + 20) / 58, 2)
        let depth = min(front, back)
        guard depth < 1 else { return -1000 }
        if depth > 0.88 { return 900 }
        if abs(x) < 12, y < -50, (-60 ..< 5).contains(z) { return -900 }
        if abs(abs(x) - 30) < 16, y < -45, (-45 ..< -18).contains(z) { return -60 }
        if abs(abs(x) - 12) < 6, abs(y) < 30, (0..<30).contains(z) { return 5 }
        if abs(x) < 45, y > 25, (-60 ..< -15).contains(z) { return 60 }
        return 32
    }

    /// `gantry`: graus. `table`: onde a mesa deixou o paciente. Os cortes seguem a mesa, a cada 5 mm. `reference`: a imagem sagital que a
    /// GE põe antes dos cortes reformatados, com o meio na altura do corte 13.
    @MainActor static func axial(gantry: Double, table: Double, reference: Bool = false) throws -> IsiXViewer {
        let angle = gantry * .pi / 180, right = Vec3(x: 1, y: 0, z: 0), behind = Vec3(x: 0, y: cos(angle), z: sin(angle))
        var slices: [(geometry: IsiXImageGeometry, pixels: IsiXPixelData)] = []
        for step in 0..<28 {
            let corner = Vec3(x: 0, y: 0, z: -55 + 5 * Double(step)) + (right + behind) * (-Double(side) / 2 * spacing)
            var samples: [Float] = []
            for row in 0..<side {
                for column in 0..<side {
                    let point = corner + behind * (Double(row) * spacing) + right * (Double(column) * spacing)
                    samples.append(tissue(point.x, point.y, point.z))
                }
            }
            let geometry = IsiXImageGeometry(columns: side, rows: side, columnSpacing: spacing, rowSpacing: spacing,
                                             imagePosition: IsiXVector3(x: corner.x, y: corner.y, z: corner.z + table), rowDirection: IsiXVector3(x: 1, y: 0, z: 0),
                                             columnDirection: IsiXVector3(x: behind.x, y: behind.y, z: behind.z), sliceThickness: 5, sliceInterval: 5,
                                             sliceLocation: corner.z + table)
            slices.append((geometry, .float32(try IsiXPixelBuffer(width: side, height: side, samples: samples))))
        }
        if reference {
            let half = Double(side) / 2 * spacing
            var samples: [Float] = []
            for row in 0..<side { for column in 0..<side { samples.append(tissue(0, Double(column) * spacing - half, 10 + half - Double(row) * spacing)) } }
            let geometry = IsiXImageGeometry(columns: side, rows: side, columnSpacing: spacing, rowSpacing: spacing,
                                             imagePosition: IsiXVector3(x: 0, y: -half, z: 10 + half + table), rowDirection: IsiXVector3(x: 0, y: 1, z: 0),
                                             columnDirection: IsiXVector3(x: 0, y: 0, z: -1), sliceThickness: 5, sliceInterval: 5, sliceLocation: 0)
            slices.insert((geometry, .float32(try IsiXPixelBuffer(width: side, height: side, samples: samples))), at: 0)
        }
        let series = IsiXSeriesSummary(stubSliceCount: slices.count, studyInstanceUID: "e", seriesInstanceUID: "s", seriesDescription: "CRANIO 5.0", modality: "CT")
        let viewer = IsiXViewer(stubSeries: series, geometry: slices[0].geometry)
        viewer.stubSlices = slices
        return viewer
    }

    func testTheMiddleOfTheImageIsAtTheSameLevel() async throws {
        for gantry in [-20.0, 27.0] {
            let now = try await Self.axial(gantry: gantry, table: -900), before = try await Self.axial(gantry: 0, table: -1240)
            for slice in [6, 13, 20] {
                try await now.setCurrentSlice(slice)
                let level = await CompareCommand.align(before, to: now).level
                guard case .tilted(let degrees) = level else { return XCTFail("gantry a \(gantry) graus: \(level)") }
                XCTAssertEqual(Double(degrees), abs(gantry), accuracy: 6)
                let found = try await before.currentPosition().slice
                XCTAssertLessThanOrEqual(abs(found - slice), 1, "gantry a \(gantry) graus, corte \(slice)")
            }
        }
    }

    func testTheSameGantryInBothExams() async throws {
        let now = try await Self.axial(gantry: 18, table: -900), before = try await Self.axial(gantry: 18, table: -935)
        try await now.setCurrentSlice(12)
        let level = await CompareCommand.align(before, to: now).level
        XCTAssertEqual(level, .matched)
        let found = try await before.currentPosition().slice
        XCTAssertEqual(found, 12)
    }

    func testTheNoticeSaysThereIsATilt() {
        let place = SeriesPlace(study: "e", series: "s"), study = StudyInfo(uid: "e", date: nil, modalities: ["CT"], description: "TC CRANIO")
        let series = SeriesInfo(uid: "s", description: "CRANIO 5.0", modality: "CT", imageCount: 30)
        let plan = CompareCommand.Plan(current: place, prior: place, priorStudy: study, priorSeries: series)
        let text = MainActor.assumeIsolated { CompareCommand.outcome(plan, level: .tilted(degrees: 20), isFirst: false).text }
        XCTAssertEqual(text, "«CRANIO 5.0», no mesmo nível no meio da imagem. Os cortes têm inclinações diferentes (cerca de 20°).")
    }
}
