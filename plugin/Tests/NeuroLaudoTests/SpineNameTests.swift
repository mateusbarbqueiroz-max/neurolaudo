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
}
