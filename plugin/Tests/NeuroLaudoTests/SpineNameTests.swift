import XCTest
@testable import NeuroLaudo

/// Os nomes dos discos quando os cliques não saem como se espera.
final class SpineNameTests: XCTestCase {
    private func names(_ levels: SpineLevels) -> [String] { levels.discs.map(\.name) }

    private func cervical(_ line: Int) -> Vec3 { Vec3(x: 0, y: 0, z: 100 - 17 * Double(line)) }

    /// Um clique acima do C2-C3 empurra os nomes para baixo; desfeito, eles voltam.
    func testUndoingAClickAboveC2C3() {
        var levels = SpineLevels(first: .c2c3)
        levels.mark(cervical(0))
        levels.mark(cervical(1))
        levels.mark(cervical(-1))
        XCTAssertEqual(names(levels), ["C2-C3", "C3-C4", "C4-C5"])
        levels.undo()
        XCTAssertEqual(names(levels), ["C2-C3", "C3-C4"])
        levels.mark(cervical(2))
        XCTAssertEqual(names(levels), ["C2-C3", "C3-C4", "C4-C5"], "o primeiro clique continua sendo o C2-C3")
    }

    /// Levado para cima de outro e trazido de volta com o mouse, o disco não muda o nome dos outros.
    func testDraggingADiscPastAnotherAndBack() {
        var levels = SpineLevels(first: .c2c3)
        levels.mark(cervical(0))
        levels.mark(cervical(1))
        levels.move(1, to: cervical(-1))
        levels.move(1, to: cervical(1))
        XCTAssertEqual(names(levels), ["C2-C3", "C3-C4"])
        XCTAssertEqual(levels.discs.map(\.point), [cervical(0), cervical(1)])
    }

    /// Desfazer um clique que acertou um disco devolve o lugar dele, e não tira outro.
    func testUndoPutsBackTheDiscThatWasMoved() {
        var levels = SpineLevels(first: .l5s1)
        let points = [Vec3(x: 0, y: 22, z: 6), Vec3(x: 0, y: 6, z: 38), Vec3(x: 0, y: 1, z: 73)]
        for point in points { levels.mark(point) }
        levels.mark(Vec3(x: 0, y: 10, z: 33))
        XCTAssertEqual(levels.discs.count, 3)
        levels.undo()
        XCTAssertEqual(levels.discs.map(\.point), points.reversed())
        levels.undo()
        XCTAssertEqual(names(levels), ["L4-L5", "L5-S1"])
    }

    /// Arrastado um disco e desfeito o clique seguinte, o disco fica onde foi posto.
    func testUndoKeepsADragOfAnotherDisc() {
        var levels = SpineLevels(first: .l5s1)
        levels.mark(Vec3(x: 0, y: 22, z: 6))
        levels.mark(Vec3(x: 0, y: 6, z: 38))
        levels.move(0, to: Vec3(x: 0, y: 20, z: 4))
        levels.undo()
        XCTAssertEqual(levels.discs.map(\.point), [Vec3(x: 0, y: 20, z: 4)])
    }

    // MARK: o sacro inclinado

    /// Com o sacro inclinado, a frente do L5-S1 fica na altura do L4-L5: o clique no de cima é outro disco, e não o acerto deste.
    func testTheDiscAboveATiltedSacrum() {
        var levels = SpineLevels(first: .l5s1)
        levels.mark(Vec3(x: 0, y: 42, z: -43))
        levels.mark(Vec3(x: 0, y: 2, z: -33))
        XCTAssertEqual(names(levels), ["L4-L5", "L5-S1"])
    }

    /// As duas pontas do mesmo disco: o segundo clique o acerta.
    func testBothEndsOfATiltedDisc() {
        var levels = SpineLevels(first: .l5s1)
        levels.mark(Vec3(x: 0, y: 47, z: -38))
        levels.mark(Vec3(x: 0, y: 27, z: -58))
        XCTAssertEqual(names(levels), ["L5-S1"])
        // Na torácica alta os discos também são inclinados.
        var thoracic = SpineLevels(first: DiscLevel(index: 6))
        thoracic.mark(Vec3(x: 0, y: 8, z: 5))
        thoracic.mark(Vec3(x: 0, y: -8, z: -5))
        XCTAssertEqual(names(thoracic), ["T1-T2"])
    }

    private func label(_ levels: SpineLevels, at point: Vec3, tilt: Double = 0) -> String? {
        let angle = tilt * .pi / 180
        return levels.label(origin: point, normal: Vec3(x: 0, y: -sin(angle), z: cos(angle)), center: point)
    }

    /// Com um disco só não se sabe o tamanho da pessoa: o nome da vértebra não chega ao disco vizinho.
    func testOnlyOneDiscDoesNotNameTheNextOne() {
        var levels = SpineLevels(first: .l5s1)
        levels.mark(Vec3(x: 0, y: 37, z: -48))
        XCTAssertEqual(label(levels, at: Vec3(x: 0, y: 30, z: -46)), "L5-S1")
        XCTAssertEqual(label(levels, at: Vec3(x: 0, y: 25, z: -36)), "L5")
        XCTAssertNil(label(levels, at: Vec3(x: 0, y: 20, z: -24)))
        XCTAssertEqual(label(levels, at: Vec3(x: 0, y: 40, z: -58)), "S1")
    }

    /// O bloco axial do L5-S1 chega a 55° de inclinação: o nível aparece também nos cortes abaixo do disco, e com ele só marcado.
    func testAVeryTiltedBlock() {
        let points = [(47.0, -49.0), (24, -19), (12, 17), (11, 53), (19, 88), (31, 121)].map { Vec3(x: 0, y: $0.0, z: $0.1) }
        var levels = SpineLevels(first: .l5s1)
        for (count, point) in points.enumerated() {
            levels.mark(point)
            for tilt in [40.0, 50, 55] {
                let angle = tilt * .pi / 180, up = Vec3(x: 0, y: -sin(angle), z: cos(angle))
                for step in [-4.0, 0, 4] { XCTAssertEqual(label(levels, at: points[0] + up * step, tilt: tilt), "L5-S1", "\(count + 1) disco(s), \(tilt)°, \(step) mm") }
                XCTAssertEqual(label(levels, at: points[0] + up * -12, tilt: tilt), "S1")
                XCTAssertEqual(levels.sideLabels(origin: points[0], normal: up), [], "é um axial, e não um coronal")
            }
        }
        // No coronal e no sagital, os nomes dos discos.
        for normal in [Vec3(x: 0, y: 1, z: 0), Vec3(x: 0, y: 0.94, z: 0.34), Vec3(x: 1, y: 0, z: 0), Vec3(x: 0.94, y: 0, z: 0.34)] {
            XCTAssertNil(levels.label(origin: points[0], normal: normal, center: points[0]))
            XCTAssertEqual(levels.sideLabels(origin: points[0], normal: normal).count, points.count)
        }
    }

    // MARK: disco esquecido

    /// Em gente pequena, a distância com um disco esquecido é a habitual de um adulto: duas distâncias já dizem o tamanho da pessoa.
    func testAForgottenDiscInASmallPerson() {
        func marked(_ heights: [Double]) -> SpineLevels {
            var levels = SpineLevels(first: .l5s1)
            for height in heights { levels.mark(Vec3(x: 0, y: 0, z: height)) }
            return levels
        }
        XCTAssertEqual(marked([0, 26, 78]).missing?.above.name, "L3-L4")
        XCTAssertEqual(names(marked([0, 26, 78])), ["L3-L4?", "L4-L5", "L5-S1"])
        XCTAssertNil(marked([0, 26, 52]).missing)
        XCTAssertNil(marked([0, 22, 55]).missing, "uma vértebra achatada")
    }
}
