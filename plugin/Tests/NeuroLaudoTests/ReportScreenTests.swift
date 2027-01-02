//  NeuroLaudo — com as imagens em outro monitor, o laudo continua à vista quando o IsiX vem para a frente, e os avisos não o cobrem.

import XCTest
@testable import NeuroLaudo

final class ReportScreenTests: XCTestCase {
    // O laudo e a lista no monitor da esquerda; as imagens no da direita.
    private let images = [CGRect(x: 1920, y: 0, width: 2560, height: 1440)]
    private let left = CGRect(x: 0, y: 0, width: 1920, height: 1080)
    private let report = ScreenWindow(number: 50, isOurs: false, frame: CGRect(x: 0, y: 25, width: 1920, height: 1055))
    private let list = ScreenWindow(number: 7, isOurs: true, frame: CGRect(x: 0, y: 31, width: 1920, height: 959))
    private let image = ScreenWindow(number: 11, isOurs: true, frame: CGRect(x: 2039, y: 104, width: 610, height: 668))

    private func text(_ places: [ReportScreen.Place]) -> [String] { places.map { "\($0.window) sob \($0.under)" } }
    private func lowered(_ order: [ScreenWindow], images: [CGRect]? = nil) -> [String] {
        text(ReportScreen(order: order, images: images ?? self.images).outside)
    }

    func testTheListGoesBackUnderTheReport() {
        XCTAssertEqual(lowered([report, image, list]), ["7 sob 50"])
    }

    func testAListInSightStaysInSight() {
        XCTAssertEqual(lowered([list, report, image]), [], "a lista já estava por cima do laudo")
        let half = ScreenWindow(number: 50, isOurs: false, frame: CGRect(x: 960, y: 25, width: 960, height: 1055))
        let leftList = ScreenWindow(number: 7, isOurs: true, frame: CGRect(x: 0, y: 31, width: 950, height: 959))
        XCTAssertEqual(lowered([half, leftList, image]), [], "lado a lado, nada cobre nada")
    }

    func testItGoesUnderTheLowestWindowThatCoveredIt() {
        // O Laudite e a página do PACS, lado a lado, por cima da lista; o Finder estava embaixo dela.
        let pacs = ScreenWindow(number: 60, isOurs: false, frame: CGRect(x: 0, y: 25, width: 900, height: 1055))
        let half = ScreenWindow(number: 50, isOurs: false, frame: CGRect(x: 900, y: 25, width: 1020, height: 1055))
        let finder = ScreenWindow(number: 70, isOurs: false, frame: CGRect(x: 100, y: 100, width: 800, height: 500))
        XCTAssertEqual(lowered([half, pacs, list, finder, image]), ["7 sob 60"])
    }

    func testOtherWindowsOfTheSameMonitorKeepTheirOrder() {
        // A busca no PACS e a lista, as duas embaixo do laudo: a mais funda volta primeiro, para a outra ficar entre ela e o laudo.
        let query = ScreenWindow(number: 8, isOurs: true, frame: CGRect(x: 200, y: 200, width: 1200, height: 700))
        XCTAssertEqual(lowered([report, query, list, image]), ["7 sob 50", "8 sob 50"])
    }

    func testImagesAreNeverLowered() {
        // Um programa qualquer por cima das imagens: o clique nelas as traz para a frente, como sempre.
        let other = ScreenWindow(number: 80, isOurs: false, frame: CGRect(x: 2100, y: 200, width: 900, height: 700))
        XCTAssertEqual(lowered([other, image]), [])
        // Imagens também no monitor da lista, ou um monitor só: nada muda.
        XCTAssertEqual(lowered([report, list, image], images: images + [left]), [], "é o clique, e não o exame que abre, que mexe neles")
        XCTAssertEqual(lowered([report, list], images: []), [], "sem saber onde ficam as imagens, não mexe em nada")
    }

    // MARK: quando o laudo volta

    func testAClickOnAnImageGivesTheReportBack() {
        var screen = ReportScreen(order: [report, image, list], images: images)
        XCTAssertEqual(text(screen.clicked(11, on: 0)), ["7 sob 50"])
        XCTAssertEqual(text(screen.clicked(11, on: 0)), ["7 sob 50"], "o IsiX pode ter trazido a lista outra vez")
    }

    func testAClickOnTheListKeepsItInSight() {
        var screen = ReportScreen(order: [report, image, list], images: images)
        XCTAssertEqual(text(screen.clicked(7, on: nil)), [])
        XCTAssertEqual(text(screen.clicked(11, on: 0)), [], "quem foi à lista pode querer vê-la ao lado das imagens")
        // O exame escolhido nela abriu: ela já serviu.
        XCTAssertEqual(text(screen.opened()), ["7 sob 50"])
        XCTAssertEqual(text(screen.clicked(11, on: 0)), ["7 sob 50"])
    }

    func testTheListCalledByACommandStaysInSight() {
        var screen = ReportScreen(order: [report, image, list], images: images)
        XCTAssertEqual(screen.called(7, sinceAction: 30)?.window, 7, "o que ainda a poria embaixo do laudo para aí")
        XCTAssertEqual(text(screen.clicked(11, on: 0)), [])
        var other = ReportScreen(order: [report, image, list], images: images)
        XCTAssertNil(other.called(11, sinceAction: 0))
        XCTAssertEqual(text(other.clicked(11, on: 0)), ["7 sob 50"], "não foi a lista que se chamou")
    }

    func testAClickElsewhereChangesNothing() {
        // O painel fixo no monitor do laudo.
        var screen = ReportScreen(order: [report, image, list], images: images)
        XCTAssertEqual(text(screen.clicked(99, on: nil)), [])
        XCTAssertEqual(text(screen.clicked(11, on: 0)), ["7 sob 50"])
    }

    // MARK: imagens nos dois monitores, com o laudo por cima das de um deles

    // A barra de ferramentas e a imagem do monitor do laudo; a lista de exames, atrás de tudo.
    private let leftBar = ScreenWindow(number: 20, isOurs: true, frame: CGRect(x: 0, y: 0, width: 1920, height: 104))
    private let leftImage = ScreenWindow(number: 21, isOurs: true, frame: CGRect(x: 119, y: 104, width: 1801, height: 976))

    private func both() -> ReportScreen { ReportScreen(order: [report, leftBar, leftImage, image, list], images: [left] + images) }

    func testAClickInOneMonitorLeavesTheOtherAsItWas() {
        var screen = both()
        XCTAssertEqual(text(screen.clicked(11, on: 1)), ["7 sob 50", "21 sob 50", "20 sob 50"], "da mais funda para a mais alta")
    }

    func testAClickInTheMonitorOfTheReportShowsItsImages() {
        var screen = both()
        XCTAssertEqual(text(screen.clicked(21, on: 0)), [])
        XCTAssertEqual(text(screen.clicked(11, on: 1)), [], "quem foi às imagens dali quer continuar a vê-las")
    }

    func testAnExamThatOpensInBothMonitorsStaysInSight() {
        var screen = both()
        XCTAssertEqual(text(screen.opened()), [])
        XCTAssertEqual(text(screen.clicked(11, on: 1)), [], "o IsiX reaproveita as janelas: as do laudo já são do exame novo")
    }

    func testTheListCalledOverTheImagesStaysInSight() {
        var screen = both()
        XCTAssertEqual(screen.called(7, sinceAction: 0.2)?.screen, 0)
        XCTAssertEqual(text(screen.clicked(11, on: 1)), [])
    }

    func testTheTurnThatTheSystemPassesIsNotACall() {
        // Um a dois segundos depois do clique, o macOS passa a vez à barra de ferramentas do monitor do laudo, sem ninguém pedir.
        var screen = both()
        _ = screen.clicked(11, on: 1)
        XCTAssertNil(screen.called(20, sinceAction: 1.6))
        XCTAssertEqual(text(screen.clicked(11, on: 1)), ["7 sob 50", "21 sob 50", "20 sob 50"])
    }

    func testWithOneMonitorAClickShowsEverything() {
        var screen = ReportScreen(order: [report, leftBar, leftImage, list], images: [left])
        XCTAssertEqual(text(screen.clicked(21, on: 0)), [])
        XCTAssertEqual(text(screen.opened()), [])
    }

    func testWhenTheTurnGoesBackEverythingGoesBack() {
        // ⌃⌥X mostra a lista por um instante: a página do PACS, ao lado do laudo, não pode ficar embaixo dela, nem com um monitor só.
        let half = ScreenWindow(number: 50, isOurs: false, frame: CGRect(x: 0, y: 25, width: 960, height: 1055))
        let pacs = ScreenWindow(number: 60, isOurs: false, frame: CGRect(x: 960, y: 25, width: 960, height: 1055))
        XCTAssertEqual(text(ReportScreen(order: [half, pacs, list], images: [left]).covered), ["7 sob 60"])
        XCTAssertEqual(text(ReportScreen(order: [half, pacs, list], images: images).covered), ["7 sob 60"])
    }

    // MARK: em que monitor saem os avisos

    func testNoticesStayWithTheImages() {
        // Monitores: 0, o do laudo; 1, o das imagens.
        XCTAssertEqual(NoticeScreen.choose(images: [1, 1], all: [1], report: 0), 1)
        XCTAssertEqual(NoticeScreen.choose(images: [], all: [1], report: 0), 1, "exame concluído: o aviso não cobre o laudo")
        XCTAssertEqual(NoticeScreen.choose(images: [1, 0], all: [0, 1], report: nil), 1, "com o IsiX na frente, junto da série ativa")
    }

    func testNoticesAvoidTheReportWhenImagesAreOnBothMonitors() {
        XCTAssertEqual(NoticeScreen.choose(images: [0, 1], all: [0, 1], report: 0), 1)
        XCTAssertEqual(NoticeScreen.choose(images: [0, 0], all: [0, 1], report: 0), 1, "as imagens do outro monitor foram fechadas")
    }

    func testOneMonitor() {
        XCTAssertEqual(NoticeScreen.choose(images: [0], all: [0], report: 0), 0)
        XCTAssertNil(NoticeScreen.choose(images: [], all: [], report: 0))
    }

    // MARK: o laudo em tela cheia, com a lista escondida atrás dele

    private let right = CGRect(x: 1920, y: -360, width: 2560, height: 1440)

    /// A janela invisível fica no monitor das imagens. Se a lista está em um que também as recebe, ou se só há um, não é preciso.
    func testTheAnchorGoesToTheMonitorOfTheImages() {
        let list = CGRect(x: 0, y: 90, width: 1920, height: 950)
        XCTAssertEqual(HiddenList.anchor(list: list, images: [right]), CGPoint(x: 3200, y: 360))
        XCTAssertNil(HiddenList.anchor(list: list, images: [left, right]))
        XCTAssertNil(HiddenList.anchor(list: list, images: [left]))
        XCTAssertNil(HiddenList.anchor(list: list, images: []))
    }

    /// O botão do PACS é um clique na página, e o link às vezes demora: o laudo fica. ⌘Tab e o Dock são para ver a lista.
    func testALinkIsNotACallForTheList() {
        func called(click: Double, key: Double, dock: Bool = false) -> Bool {
            HiddenList.isCalled(sinceClick: click, sinceKey: key, isOnDock: dock)
        }
        XCTAssertFalse(called(click: 0.4, key: 20))
        XCTAssertFalse(called(click: 12, key: 40), "o link demorou")
        XCTAssertFalse(called(click: 12, key: 8), "o link demorou, e uma tecla no meio")
        XCTAssertFalse(called(click: 12, key: 40, dock: true), "o link demorou, com o ponteiro parado no Dock")
        XCTAssertTrue(called(click: 30, key: 0.1), "⌘Tab")
        XCTAssertTrue(called(click: 0.2, key: 20, dock: true), "Dock")
    }

    /// Com a altura crescendo para baixo, como na lista de janelas do macOS.
    func testTheDockIsOnOneSideOfAMonitorAndOnlyWhenShown() {
        let low = CGPoint(x: 900, y: 1035)
        XCTAssertTrue(HiddenList.isOnDock(low, docks: [left], side: "bottom", tile: 48))
        XCTAssertFalse(HiddenList.isOnDock(low, docks: [], side: "bottom", tile: 48), "o botão do PACS na beirada da página em tela cheia")
        XCTAssertFalse(HiddenList.isOnDock(low, docks: [right], side: "bottom", tile: 48), "o Dock no outro monitor")
        XCTAssertFalse(HiddenList.isOnDock(CGPoint(x: 900, y: 600), docks: [left], side: "bottom", tile: 48))
        XCTAssertTrue(HiddenList.isOnDock(CGPoint(x: 20, y: 500), docks: [left], side: "left", tile: 48))
        XCTAssertTrue(HiddenList.isOnDock(CGPoint(x: 1900, y: 500), docks: [left], side: "right", tile: 48))
    }

    /// Que parte de um monitor está atrás do laudo. Em tela cheia, as imagens daquele monitor nem aparecem na lista de janelas.
    func testHowMuchOfAMonitorIsBehindTheReport() {
        let monitor = CGRect(x: -1920, y: 0, width: 1920, height: 1080)
        let images = ScreenWindow(number: 1, isOurs: true, frame: monitor.insetBy(dx: 60, dy: 52))
        let half = ScreenWindow(number: 2, isOurs: false, frame: CGRect(x: -960, y: 0, width: 960, height: 1080))
        let whole = ScreenWindow(number: 3, isOurs: false, frame: monitor), elsewhere = ScreenWindow(number: 4, isOurs: false, frame: monitor.offsetBy(dx: 1920, dy: 0))
        XCTAssertEqual(ScreenWindow.hidden(monitor, behind: [half, images]), 0.5, accuracy: 0.03)
        XCTAssertEqual(ScreenWindow.hidden(monitor, behind: [elsewhere, images, half]), 0.03, accuracy: 0.05)
        XCTAssertEqual(ScreenWindow.hidden(monitor, behind: [whole]), 1)
        XCTAssertEqual(ScreenWindow.hidden(monitor, behind: []), 0)
    }
}
