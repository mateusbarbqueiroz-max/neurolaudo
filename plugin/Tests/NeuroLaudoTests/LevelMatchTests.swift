import XCTest
@testable import NeuroLaudo

final class LevelMatchTests: XCTestCase {
    /// Uma cabeça de mentira: elipsoide com crânio, ventrículos e uma marca de um lado, cortada em axial.
    /// `head`: altura do centro da cabeça na coordenada da mesa.
    private func head(center: Double, x: Double = 0, y: Double = 0, positions: [Double], spacing: Double = 1.6, size: Int = 128,
                      gain: Float = 1, noise: Float = 0, offset: Float = 0) -> [SliceImage] {
        var seed: UInt64 = 7
        func random() -> Float {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return Float(seed >> 40) / Float(1 << 24) - 0.5
        }
        return positions.map { z in
            var pixels = [Float](repeating: 0, count: size * size)
            for row in 0..<size {
                for column in 0..<size {
                    let px: Double = Double(column - size / 2) * spacing - x
                    let py: Double = Double(row - size / 2) * spacing - y
                    let pz = z - center
                    let rx = px / 70, ry = py / 90, rz = pz / 75
                    let r: Double = rx * rx + ry * ry + rz * rz
                    var value: Float = 0
                    if r < 1 { value = r > 0.88 ? 200 : 100 }
                    // Ventrículos só na metade de cima; base do crânio só embaixo.
                    if r < 0.88, abs(abs(px) - 12) < 6, abs(py) < 30, (0..<30).contains(pz) { value = 20 }
                    if r < 0.88, abs(px) < 45, abs(py) < 12, (-50 ..< -30).contains(pz) { value = 190 }
                    let grain: Float = noise * random()
                    pixels[row * size + column] = value * gain + offset + grain
                }
            }
            return SliceImage(position: z, width: size, height: size, columnSpacing: spacing, rowSpacing: spacing, pixels: pixels)
        }
    }

    private func stack(_ images: [SliceImage], isCT: Bool = false) throws -> LevelStack {
        try XCTUnwrap(LevelMatch.stack(images.map { LevelMatch.sketch($0, isCT: isCT) }))
    }

    private func every(_ step: Double, from: Double, count: Int) -> [Double] { (0..<count).map { from + Double($0) * step } }

    func testFindsTheTableShift() throws {
        let now = try stack(head(center: 0, positions: every(5, from: -80, count: 34)))
        for shift in [-37.0, -8.0, 0.0, 12.5, 60.0] {
            let before = try stack(head(center: shift, positions: every(5, from: shift - 82, count: 34)))
            let found = try XCTUnwrap(LevelMatch.offset(from: now, to: before))
            XCTAssertEqual(found.offsetMM, shift, accuracy: 1.5, "deslocamento de \(shift) mm")
            XCTAssertGreaterThan(found.score, 0.9)
        }
    }

    /// Outro aparelho: espessura, matriz, brilho e ruído diferentes, e a cabeça fora do centro.
    func testDifferentScanner() throws {
        let now = try stack(head(center: 3, positions: every(5, from: -78, count: 32), noise: 20))
        let before = try stack(head(center: 40, x: 14, y: -11, positions: every(1.5, from: -45, count: 112), spacing: 0.9, size: 256,
                                    gain: 3.1, noise: 60, offset: 15))
        let found = try XCTUnwrap(LevelMatch.offset(from: now, to: before))
        XCTAssertEqual(found.offsetMM, 37, accuracy: 2)
    }

    /// O exame anterior só cobre parte da cabeça.
    func testPartialCoverage() throws {
        let now = try stack(head(center: 0, positions: every(5, from: -80, count: 34)))
        let before = try stack(head(center: 20, positions: every(5, from: 0, count: 20)))
        let found = try XCTUnwrap(LevelMatch.offset(from: now, to: before))
        XCTAssertEqual(found.offsetMM, 20, accuracy: 2.5)
    }

    func testNothingToAlign() throws {
        let empty = [SliceImage(position: 0, width: 64, height: 64, columnSpacing: 3, rowSpacing: 3, pixels: [Float](repeating: 0, count: 4096))]
        XCTAssertNil(LevelMatch.stack(empty.map { LevelMatch.sketch($0, isCT: false) }))
        // Pixels que não batem com o tamanho: não derruba o programa.
        let broken = SliceImage(position: 0, width: 64, height: 64, columnSpacing: 3, rowSpacing: 3, pixels: [1, 2, 3])
        XCTAssertEqual(LevelMatch.sketch(broken, isCT: false).cells.max(), 0)
    }

    func testProportionalFallback() throws {
        let now = try stack(head(center: 0, positions: every(5, from: -80, count: 34)))
        let before = try stack(head(center: 100, positions: every(10, from: 20, count: 17)))
        XCTAssertEqual(try XCTUnwrap(LevelMatch.proportional(0, from: now, to: before)), 100, accuracy: 8)
    }
}
