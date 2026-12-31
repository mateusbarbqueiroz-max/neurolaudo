import XCTest
@testable import NeuroLaudo

final class LevelMatchTests: XCTestCase {
    /// Uma cabeça de mentira: elipsoide com crânio, ventrículos e uma marca de um lado, cortada em axial.
    /// `center`: altura do centro da cabeça na coordenada da mesa. `hasFace`: testa alta, occipital baixo, órbitas, seios e cerebelo.
    /// `pitch`: graus entre os cortes e a cabeça; com `isGantry`, foi o gantry que inclinou, e os cortes seguem a mesa.
    private func head(center: Double, x: Double = 0, y: Double = 0, positions: [Double], spacing: Double = 1.6, size: Int = 128,
                      gain: Float = 1, noise: Float = 0, offset: Float = 0, pitch: Double = 0, isGantry: Bool = false,
                      hasFace: Bool = false) -> [SliceImage] {
        let turn = pitch * .pi / 180, cosine = cos(turn), sine = sin(turn)
        var seed: UInt64 = 7
        func random() -> Float {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return Float(seed >> 40) / Float(1 << 24) - 0.5
        }
        return positions.map { z in
            var pixels = [Float](repeating: 0, count: size * size)
            let along = z - center, slide = isGantry ? -along * tan(turn) : 0
            for row in 0..<size {
                for column in 0..<size {
                    let px: Double = Double(column - size / 2) * spacing - x
                    let across: Double = Double(row - size / 2) * spacing - y + slide
                    let py: Double = across * cosine + along * sine
                    let pz: Double = along * cosine - across * sine
                    let rx = px / 70, ry = py / 90, rz = pz / 75
                    var r: Double = rx * rx + ry * ry + rz * rz
                    if hasFace {
                        let front: Double = rx * rx + pow((py + 25) / 62, 2) + pow((pz - 20) / 70, 2)
                        let back: Double = rx * rx + pow((py - 30) / 60, 2) + pow((pz + 20) / 58, 2)
                        r = min(front, back)
                    }
                    var value: Float = 0
                    if r < 1 { value = r > 0.88 ? 200 : 100 }
                    // Ventrículos só na metade de cima; base do crânio só embaixo.
                    if r < 0.88, abs(abs(px) - 12) < 6, abs(py) < 30, (0..<30).contains(pz) { value = 20 }
                    if r < 0.88, abs(px) < 45, abs(py) < 12, (-50 ..< -30).contains(pz) { value = 190 }
                    if hasFace, r < 0.88 {
                        if abs(abs(px) - 30) < 16, py < -45, (-45 ..< -18).contains(pz) { value = 60 }
                        if abs(px) < 12, py < -50, (-60 ..< 5).contains(pz) { value = 0 }
                        if abs(px) < 45, py > 25, (-60 ..< -15).contains(pz) { value = 125 }
                    }
                    let grain: Float = noise * random()
                    pixels[row * size + column] = value * gain + offset + grain
                }
            }
            return SliceImage(position: z, width: size, height: size, columnSpacing: spacing, rowSpacing: spacing,
                              top: slide - Double(size / 2) * spacing, pixels: pixels)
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

    /// A cabeça mais ou menos fletida que no outro exame: vale o nível do meio da imagem, e o programa sabe que há inclinação.
    func testTheHeadIsTiltedInTheOtherExam() throws {
        let now = try stack(head(center: 0, positions: every(5, from: -45, count: 26), hasFace: true))
        for (pitch, shift) in [(-24.0, 24.0), (-18.0, -31.0), (0.0, 12.0), (14.0, 8.0), (18.0, -12.0)] {
            let before = try stack(head(center: shift, positions: every(5, from: shift - 35, count: 24), noise: 10, pitch: pitch, hasFace: true))
            let found = try XCTUnwrap(LevelMatch.offset(from: now, to: before))
            XCTAssertEqual(found.offset(at: 0), shift, accuracy: 5, "cabeça a \(pitch) graus")
            XCTAssertEqual(abs(found.tilt), abs(pitch), accuracy: 5, "cabeça a \(pitch) graus")
        }
    }

    /// Um exame com o gantry inclinado, em que cada corte também anda no plano da imagem, e o outro em axial reto.
    func testTheGantryIsTiltedInOneExam() throws {
        for pitch in [-20.0, 16.0, 24.0] {
            let cosine = cos(pitch * .pi / 180)
            let now = try stack(head(center: 0, positions: every(5, from: -55, count: 25), pitch: pitch, isGantry: true, hasFace: true))
            let before = try stack(head(center: 60, positions: every(5, from: -10, count: 28), noise: 10, hasFace: true))
            let found = try XCTUnwrap(LevelMatch.offset(from: now, to: before)), back = try XCTUnwrap(LevelMatch.offset(from: before, to: now))
            // O meio da imagem segue a mesa: a cada milímetro entre os cortes, 1 / cosseno na mesa.
            for position in [-40.0, 0, 50] {
                XCTAssertEqual(position + found.offset(at: position), 60 + position / cosine, accuracy: 5, "gantry a \(pitch) graus, corte em \(position)")
            }
            XCTAssertEqual(60 + back.offset(at: 60), 0, accuracy: 5, "gantry a \(pitch) graus, no anterior")
            XCTAssertEqual(abs(found.tilt), abs(pitch), accuracy: 5)
        }
        // Os dois com o mesmo gantry: nada a inclinar.
        let now = try stack(head(center: 0, positions: every(5, from: -55, count: 25), pitch: 20, isGantry: true, hasFace: true))
        let before = try stack(head(center: -30, positions: every(5, from: -88, count: 26), noise: 10, pitch: 20, isGantry: true, hasFace: true))
        let found = try XCTUnwrap(LevelMatch.offset(from: now, to: before))
        XCTAssertEqual(found.offset(at: 0), -30, accuracy: 2)
        XCTAssertEqual(found.tilt, 0, accuracy: 3)
    }

    /// O exame anterior só cobre parte da cabeça.
    func testPartialCoverage() throws {
        let now = try stack(head(center: 0, positions: every(5, from: -80, count: 34)))
        let before = try stack(head(center: 20, positions: every(5, from: 0, count: 20)))
        let found = try XCTUnwrap(LevelMatch.offset(from: now, to: before))
        XCTAssertEqual(found.offsetMM, 20, accuracy: 2.5)
    }

    /// Uma base de crânio de mentira, com estruturas dos dois lados que mudam a cada corte: órbitas, rochedos, tronco e quarto ventrículo.
    /// O campo é `size` x `spacing`, centrado em (x, y) da cabeça.
    private func base(center: Double, x: Double = 0, y: Double = 0, positions: [Double], spacing: Double, size: Int, gain: Float = 1) -> [SliceImage] {
        positions.map { z in
            let h = z - center
            var pixels = [Float](repeating: 0, count: size * size)
            // Meia largura e meio comprimento da cabeça crescem de baixo para cima.
            let wide = 58 + 0.35 * (h + 40), long = 72 + 0.45 * (h + 40)
            for row in 0..<size {
                for column in 0..<size {
                    let px = (Double(column) - Double(size - 1) / 2) * spacing + x, py = (Double(row) - Double(size - 1) / 2) * spacing + y
                    let r = (px / wide) * (px / wide) + (py / long) * (py / long)
                    guard r < 1 else { continue }
                    var value: Float = r > 0.86 ? 220 : 110
                    let petrous = abs(py - 0.7 * abs(px) + 22) < 9 && abs(px) > 10 && abs(h) < 11
                    let orbit = (abs(px) - 30) * (abs(px) - 30) + (py + 52) * (py + 52) < 190 && h > -4 && h < 26
                    let ventricle = abs(px) < 7 && abs(py - 18) < 6 && h > -8 && h < 14
                    let sinus = abs(px) < 13 && py < -34 && h > -30 && h < 8
                    if petrous || sinus { value = 12 }
                    if orbit { value = 170 }
                    if ventricle { value = 30 }
                    pixels[row * size + column] = value * gain
                }
            }
            return SliceImage(position: z, width: size, height: size, columnSpacing: spacing, rowSpacing: spacing, pixels: pixels)
        }
    }

    /// Blocos finos sobre os ouvidos internos: um deles com campo pequeno e a cabeça em outro lugar do campo.
    func testThinSlabsWithTheHeadOffCenter() throws {
        for (x, y) in [(16.0, 10.0), (-14, -12)] {
            let now = try stack(base(center: 0, positions: every(3, from: -18, count: 12), spacing: 0.8, size: 256))
            let before = try stack(base(center: 40, x: x, y: y, positions: every(0.7, from: 24, count: 44), spacing: 0.35, size: 256, gain: 2.4))
            let found = try XCTUnwrap(LevelMatch.offset(from: now, to: before), "\(x), \(y)")
            XCTAssertEqual(found.offsetMM, 40, accuracy: 3, "\(x), \(y)")
        }
    }

    /// Quem fez os exames centrou os dois blocos nos ouvidos: com as duas pistas de acordo, não há dúvida. Se um deles foi feito em
    /// outra altura, vale a imagem, mas fica a dúvida.
    func testTwoSlabsOnTheSameTarget() throws {
        let now = try stack(base(center: 0, positions: every(3, from: -18, count: 12), spacing: 0.8, size: 256))
        let same = try stack(base(center: 40, x: 8, y: -6, positions: every(3, from: 23, count: 12), spacing: 0.7, size: 256))
        let found = try XCTUnwrap(LevelMatch.offset(from: now, to: same, isSameTarget: true))
        XCTAssertEqual(found.offsetMM, 40, accuracy: 3)
        XCTAssertTrue(found.isCertain)
        let other = try stack(base(center: 40, x: 8, y: -6, positions: every(3, from: 38, count: 12), spacing: 0.7, size: 256))
        let doubtful = try XCTUnwrap(LevelMatch.offset(from: now, to: other, isSameTarget: true))
        XCTAssertEqual(doubtful.offsetMM, 40, accuracy: 4)
        XCTAssertFalse(doubtful.isCertain)
    }

    /// Cortes todos iguais não dizem a altura: vale o meio do bloco, com dúvida.
    func testSlabsWithoutAnyLandmark() throws {
        func tube(_ positions: [Double]) -> [SliceImage] {
            positions.map { z in
                var pixels = [Float](repeating: 0, count: 128 * 128)
                for i in pixels.indices {
                    let x: Double = Double(i % 128 - 64) * 1.6, y: Double = Double(i / 128 - 64) * 1.6
                    let rx: Double = x / 60, ry: Double = y / 80
                    guard rx * rx + ry * ry < 1 else { continue }
                    pixels[i] = x > 20 ? 150 : 100
                }
                return SliceImage(position: z, width: 128, height: 128, columnSpacing: 1.6, rowSpacing: 1.6, pixels: pixels)
            }
        }
        let now = try stack(tube(every(4, from: 0, count: 9))), before = try stack(tube(every(4, from: 60, count: 11)))
        let found = try XCTUnwrap(LevelMatch.offset(from: now, to: before, isSameTarget: true))
        XCTAssertEqual(found.offsetMM, 64, accuracy: 1.5)
        XCTAssertFalse(found.isCertain)
    }

    /// Um bloco fino em um exame, a cabeça inteira no outro, em cortes de 5 mm: o erro fica abaixo de um corte.
    func testThinSlabAgainstTheWholeHead() throws {
        let slab = try stack(base(center: 0, x: 12, y: -9, positions: every(3, from: -20, count: 13), spacing: 0.5, size: 256))
        let whole = try stack(base(center: -25, positions: every(5, from: -65, count: 26), spacing: 0.9, size: 256, gain: 0.6))
        XCTAssertEqual(try XCTUnwrap(LevelMatch.offset(from: slab, to: whole)).offsetMM, -25, accuracy: 4.5)
        XCTAssertEqual(try XCTUnwrap(LevelMatch.offset(from: whole, to: slab)).offsetMM, 25, accuracy: 4.5)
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
