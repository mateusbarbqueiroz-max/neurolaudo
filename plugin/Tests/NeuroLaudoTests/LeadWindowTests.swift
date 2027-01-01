import XCTest
@testable import NeuroLaudo

/// Imagens em dois monitores: a janela que um arranjo deixou ativa continua ativa, a não ser que o usuário escolha outra.
final class LeadWindowTests: XCTestCase {
    private let lead = LeadWindow(since: 100)

    func testTheOtherMonitorTakesTheTurnWithoutAClick() {
        // Medido no Mac: o aviso do macOS chegou 1,4 s depois de abrir o exame e 1,9 s depois da tecla U.
        XCTAssertTrue(lead.isStray(now: 101.4, sinceClick: 30, sinceShortcut: nil))
        XCTAssertTrue(lead.isStray(now: 101.9, sinceClick: 30, sinceShortcut: nil))
    }

    func testAClickAfterTheArrangementIsAChoice() {
        XCTAssertFalse(lead.isStray(now: 103, sinceClick: 0.1, sinceShortcut: nil))
        XCTAssertFalse(lead.isStray(now: 103, sinceClick: 2.9, sinceShortcut: nil))
    }

    /// O clique que abriu o exame ou apertou o botão do painel veio antes do arranjo.
    func testTheClickThatAskedForTheArrangementDoesNotCount() {
        XCTAssertTrue(lead.isStray(now: 101, sinceClick: 1.2, sinceShortcut: nil))
    }

    /// ⌘ ` passa de uma janela à outra; a tecla que pediu o arranjo, ou a roda do mouse, não.
    func testAShortcutJustPressedIsAChoice() {
        XCTAssertFalse(lead.isStray(now: 103, sinceClick: 30, sinceShortcut: 0.05))
        XCTAssertTrue(lead.isStray(now: 101.5, sinceClick: 30, sinceShortcut: 1.6))
    }

    func testItDoesNotInsistForever() {
        XCTAssertFalse(lead.isStray(now: 111, sinceClick: 30, sinceShortcut: nil))
        var tired = lead
        for _ in 0..<3 {
            XCTAssertTrue(tired.isStray(now: 102, sinceClick: 30, sinceShortcut: nil))
            tired.returns += 1
        }
        XCTAssertFalse(tired.isStray(now: 102, sinceClick: 30, sinceShortcut: nil))
    }
}
