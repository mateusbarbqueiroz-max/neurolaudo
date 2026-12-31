import XCTest
@testable import NeuroLaudo

/// O eixo de simetria da cabeça, que diz onde fica o lado contralateral de uma área.
final class HeadAxisTests: XCTestCase {
    /// Uma cabeça de mentira: elipse com crânio, ventrículos e uma lesão de um lado só, girada e deslocada, em pixels de `spacing` mm.
    static func head(side: Int = 256, spacing: Double = 0.9, angle: Double, shift: Double, isCT: Bool = false, lesionMM: Double = 16,
                     extra: ((Double, Double) -> Double?)? = nil) -> [Float] {
        let turn = angle * .pi / 180
        var state: UInt64 = 7
        return (0..<side * side).map { index in
            let x = (Double(index % side) - Double(side - 1) / 2) * spacing - shift, y = (Double(index / side) - Double(side - 1) / 2) * spacing
            // As coordenadas na cabeça: `a` de lado a lado e `b` da frente para trás.
            let a = x * cos(turn) + y * sin(turn), b = -x * sin(turn) + y * cos(turn)
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            let noise = Double(state >> 40) / Double(1 << 24)
            if let value = extra?(x, y) { return Float(value) }
            let edge = (a / 72) * (a / 72) + (b / 92) * (b / 92)
            guard edge <= 1 else { return Float(isCT ? -1000 : 60 * noise) }
            if edge > 0.88 { return isCT ? 900 : 90 }
            if abs(abs(a) - 12) < 6, abs(b + 8) < 26 { return isCT ? 6 : 420 }
            // A cabeça não é igual na frente e atrás, e tem uma lesão grande à esquerda.
            if (a - 36) * (a - 36) + (b - 22) * (b - 22) < lesionMM * lesionMM { return isCT ? 70 : 800 }
            return Float((isCT ? 32 : 200) + (isCT ? 6 : 40) * noise + (b > 40 ? (isCT ? 5 : 40) : 0))
        }
    }

    private func head(side: Int = 256, spacing: Double = 0.9, angle: Double, shift: Double, isCT: Bool = false, lesionMM: Double = 16,
                      extra: ((Double, Double) -> Double?)? = nil) -> [Float] {
        Self.head(side: side, spacing: spacing, angle: angle, shift: shift, isCT: isCT, lesionMM: lesionMM, extra: extra)
    }

    private func check(_ samples: [Float], side: Int = 256, spacing: Double = 0.9, angle: Double, shift: Double, isCT: Bool = false, line: UInt = #line) throws {
        let axis = try XCTUnwrap(HeadAxis.find(samples, width: side, columnMM: spacing, rowMM: spacing, isCT: isCT), line: line)
        let turn = angle * .pi / 180, middle = Double(side - 1) / 2 * spacing
        // Um ponto a 35 mm da linha média, e o espelho dele do outro lado.
        func place(_ a: Double, _ b: Double) -> (x: Double, y: Double) {
            (middle + shift + a * cos(turn) - b * sin(turn), middle + a * sin(turn) + b * cos(turn))
        }
        for b in [-50.0, 0, 50] {
            let mirrored = axis.mirrored(place(35, b)), expected = place(-35, b)
            XCTAssertEqual(mirrored.x, expected.x, accuracy: 4, "\(b)", line: line)
            XCTAssertEqual(mirrored.y, expected.y, accuracy: 4, "\(b)", line: line)
        }
    }

    func testStraightAndTiltedHeads() throws {
        for (angle, shift) in [(0.0, 0.0), (8, 6), (-12, -14), (3, 20)] { try check(head(angle: angle, shift: shift), angle: angle, shift: shift) }
        try check(head(side: 128, spacing: 1.8, angle: -6, shift: 9), side: 128, spacing: 1.8, angle: -6, shift: 9)
    }

    /// Um tumor grande e brilhante de um lado só não puxa o eixo.
    func testALargeLesionDoesNotPullTheAxis() throws {
        for lesion in [24.0, 32] {
            try check(head(angle: 6, shift: 5, lesionMM: lesion), angle: 6, shift: 5)
            try check(head(side: 512, spacing: 0.45, angle: -4, shift: 3, isCT: true, lesionMM: lesion), side: 512, spacing: 0.45, angle: -4, shift: 3, isCT: true)
        }
    }

    /// O apoio da cabeça da tomografia, um arco atrás dela que não está centrado nela, também não.
    func testCTWithTheHeadHolder() throws {
        let samples = head(side: 512, spacing: 0.5, angle: 5, shift: -8, isCT: true) { x, y in
            let radius = ((x - 12) * (x - 12) + (y - 4) * (y - 4)).squareRoot()
            return radius > 106 && radius < 110 && y > 0 ? 120 : nil
        }
        try check(samples, side: 512, spacing: 0.5, angle: 5, shift: -8, isCT: true)
    }

    func testNothingWithoutAHead() {
        XCTAssertNil(HeadAxis.find([Float](repeating: 0, count: 128 * 128), width: 128, columnMM: 1.8, rowMM: 1.8, isCT: false))
        XCTAssertNil(HeadAxis.find((0..<128 * 128).map { Float($0 * 7919 % 251) }, width: 128, columnMM: 1.8, rowMM: 1.8, isCT: false), "só ruído")
        XCTAssertNil(HeadAxis.find([], width: 0, columnMM: 1, rowMM: 1, isCT: false))
        XCTAssertNil(HeadAxis.find([1, 2, 3, 4], width: 2, columnMM: 0, rowMM: 0, isCT: false))
    }

    /// As duas áreas são o mesmo lugar dos dois lados: a distância que falta, ou `nil`.
    func testGap() throws {
        let axis = HeadAxis(x: 100, y: 100, angle: 0)
        XCTAssertEqual(try XCTUnwrap(axis.gap((70, 80), (130, 80))), 0, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(axis.gap((70, 80), (134, 86))), 8, accuracy: 1e-9)
        XCTAssertNil(axis.gap((70, 80), (96, 80)), "do mesmo lado")
        XCTAssertNil(axis.gap((96, 80), (104, 80)), "na linha média")
        XCTAssertNil(axis.gap((70, 60), (130, 100)), "lugares diferentes")
        let tilted = HeadAxis(x: 100, y: 100, angle: 10)
        let other = tilted.mirrored((70, 60))
        XCTAssertEqual(try XCTUnwrap(tilted.gap((70, 60), other)), 0, accuracy: 1e-9)
    }
}
