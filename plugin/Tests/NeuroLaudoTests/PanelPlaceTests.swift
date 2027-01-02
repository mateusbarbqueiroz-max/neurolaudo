//  NeuroLaudo — os painéis abrem onde o usuário os deixou com aqueles monitores.

import XCTest
@testable import NeuroLaudo

final class PanelPlaceTests: XCTestCase {
    // A lista e o laudo à esquerda, as imagens à direita; a área útil desconta a barra de menus.
    private let screens = [CGRect(x: 0, y: 0, width: 1920, height: 1080), CGRect(x: 1920, y: -360, width: 2560, height: 1440)]
    private let areas = [CGRect(x: 0, y: 0, width: 1920, height: 1049), CGRect(x: 1920, y: -360, width: 2560, height: 1409)]
    private let size = CGSize(width: 432, height: 410)

    func testItOpensWhereItWasLeft() {
        XCTAssertEqual(PanelPlace.top(saved: [4028, 70], size: size, areas: areas), CGPoint(x: 4028, y: 70))
        XCTAssertEqual(PanelPlace.top(saved: [100, 900], size: size, areas: areas), CGPoint(x: 100, y: 900), "também no do laudo, se foi lá que ficou")
    }

    func testWithoutASavedPlaceThereIsNone() {
        XCTAssertNil(PanelPlace.top(saved: nil, size: size, areas: areas))
        XCTAssertNil(PanelPlace.top(saved: [4028], size: size, areas: areas))
        XCTAssertNil(PanelPlace.top(saved: [9000, 70], size: size, areas: areas), "fora de todos os monitores")
    }

    func testItFitsInTheMonitor() {
        // O painel fixo cresce com as medidas do exame: aberto perto da borda, sobe até caber.
        XCTAssertEqual(PanelPlace.top(saved: [4300, 70], size: CGSize(width: 432, height: 653), areas: areas), CGPoint(x: 4048, y: 293))
        XCTAssertEqual(PanelPlace.top(saved: [1900, 1400], size: size, areas: areas)?.y, 1049)
        // Mais alto que a tela: o título é que tem de aparecer.
        XCTAssertEqual(PanelPlace.top(saved: [100, 900], size: CGSize(width: 432, height: 2000), areas: areas), CGPoint(x: 100, y: 1049))
    }

    func testEachSetOfMonitorsHasItsOwnPlace() {
        let both = PanelPlace.key("Escalas", screens: screens)
        XCTAssertEqual(both, PanelPlace.key("Escalas", screens: screens.reversed()), "a ordem em que o macOS os lista não importa")
        XCTAssertNotEqual(both, PanelPlace.key("Escalas", screens: [screens[0]]), "em casa, só com a tela do MacBook")
        XCTAssertNotEqual(both, PanelPlace.key("ASPECTS", screens: screens))
    }
}
