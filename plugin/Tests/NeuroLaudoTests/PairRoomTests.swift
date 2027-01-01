import XCTest
@testable import NeuroLaudo

/// Onde ficam o exame atual e o anterior na comparação, com um ou mais monitores de imagens.
final class PairRoomTests: XCTestCase {
    private let wide = CGRect(x: 119, y: 104, width: 1801, height: 976)
    private let wider = CGRect(x: 2039, y: 104, width: 2441, height: 1336)
    private let tall = CGRect(x: 119, y: 104, width: 1081, height: 1496)
    private let tallToo = CGRect(x: 1319, y: 104, width: 1081, height: 1496)

    func testOneMonitorIsSplitInHalves() {
        let pair = PairRoom.frames(areas: [wide], home: 0)
        XCTAssertEqual(pair.current, CGRect(x: 119, y: 104, width: 901, height: 976))
        XCTAssertEqual(pair.prior, CGRect(x: 1020, y: 104, width: 900, height: 976))
        XCTAssertEqual(pair.screens, [0])
    }

    /// Em um monitor deitado, a metade quase não diminui a imagem: o par fica onde se lia, e o outro monitor continua com as séries.
    func testThePairStaysOnTheMonitorBeingRead() {
        for home in [0, 1] {
            let areas = [wide, wide.offsetBy(dx: 1920, dy: 0)], pair = PairRoom.frames(areas: areas, home: home)
            XCTAssertEqual(pair.screens, [home])
            XCTAssertEqual(pair.current.minX, areas[home].minX)
            XCTAssertEqual(pair.prior.maxX, areas[home].maxX)
        }
    }

    /// Em um monitor em pé, a metade seria uma tira: cada exame ocupa um monitor, o atual à esquerda.
    func testUprightMonitorsShowOneExamEach() {
        for home in [0, 1] {
            let pair = PairRoom.frames(areas: [tall, tallToo], home: home)
            XCTAssertEqual(pair.current, tall)
            XCTAssertEqual(pair.prior, tallToo)
            XCTAssertEqual(pair.screens, [0, 1])
        }
    }

    /// A janela que passa de um monitor para o outro conta no que mostra mais dela.
    func testAWindowBelongsToTheMonitorThatShowsMostOfIt() {
        let screens = [CGRect(x: 0, y: 0, width: 1920, height: 1080), CGRect(x: 1920, y: -360, width: 2560, height: 1440)]
        XCTAssertEqual(ScreenOrder.screen(of: CGRect(x: 1800, y: 100, width: 600, height: 500), among: screens), 1)
        XCTAssertEqual(ScreenOrder.screen(of: CGRect(x: 1500, y: 100, width: 600, height: 500), among: screens), 0)
        XCTAssertNil(ScreenOrder.screen(of: CGRect(x: 5000, y: 100, width: 600, height: 500), among: screens))
    }

    /// Um monitor em pé, sozinho, não tem com quem dividir.
    func testOneUprightMonitorIsSplitInHalves() {
        XCTAssertEqual(PairRoom.frames(areas: [tall], home: 0).prior.minX, 660)
    }

    /// A tela do portátil e um monitor grande: o par vai para o grande, mesmo que se lesse na pequena.
    func testThePairGoesToTheMuchLargerMonitor() {
        let laptop = CGRect(x: 119, y: 104, width: 1393, height: 840)
        XCTAssertEqual(PairRoom.frames(areas: [laptop, wider], home: 0).screens, [1])
        XCTAssertEqual(PairRoom.frames(areas: [laptop, wider], home: 1).screens, [1])
        // Entre dois parecidos, ninguém muda de lugar por pouca coisa.
        XCTAssertEqual(PairRoom.frames(areas: [wide, wider], home: 1).screens, [1])
        XCTAssertEqual(PairRoom.frames(areas: [wide, wider], home: 0).screens, [0])
    }
}
