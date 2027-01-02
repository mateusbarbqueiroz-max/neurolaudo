//  NeuroLaudo — as janelas do IsiX: lado a lado, par com o exame anterior, trava das séries e fechamento.
//  Só compila em macOS.
//
//  O kit não dá acesso às janelas. O complemento roda dentro do IsiX, então usa os mesmos comandos de menu que o
//  usuário usaria; se um deles mudar de nome em outra versão, o comando deixa de agir, sem derrubar nada.

#if canImport(AppKit)
import AppKit
import CoreData
import IsiXPluginKit

@MainActor final class AppKitDesk: NSObject, DeskManaging {
    /// Uma janela de imagens e a série que ela mostra.
    private struct Shown {
        var window: NSWindow
        var place: SeriesPlace
    }

    private var previousApp: NSRunningApplication?
    /// Quem ouve ⌘→ e ⌘← enquanto o par está na tela.
    private var seriesKeys: Any?
    private var reconstructionKeys: Any?
    private let globalKeys = GlobalKeyListener()
    /// Mantém o arranjo pedido enquanto o IsiX termina de arrumar as janelas por conta própria.
    private var settling: Task<Void, Never>?
    /// O que se repete enquanto as janelas param (`settle`).
    private var settlement: (@MainActor () -> Void)?
    /// Onde as janelas estavam quando as imagens foram enquadradas.
    private var framed: [NSRect] = []
    /// A janela que o último arranjo deixou ativa (`LeadWindow`) e os números das janelas dele.
    private var lead: LeadWindow?
    private weak var leading: NSWindow?
    private var arranged: Set<Int> = []
    /// As janelas do IsiX que as de outros programas cobriam quando ele veio para a frente; `nil`: ele não está na frente.
    private var report: ReportScreen?
    /// As que `uncover` mantém embaixo do laudo.
    private var lowered: [ReportScreen.Place] = []
    /// O clique que traz o IsiX para a frente chega antes do aviso do macOS.
    private(set) var seriesClickedAt: Date?
    private weak var clickedWindow: NSWindow?
    private var clickedAt = 0.0
    /// Quando `returnToPreviousApp` devolveu a vez ao laudo.
    private var returnedAt = 0.0
    private var uncovering: Task<Void, Never>?
    /// A janela invisível de `HiddenList`, enquanto o IsiX está atrás de outro programa.
    private var anchor: NSWindow?
    private var onTransfer: (@MainActor @Sendable (String) -> Void)?

    override init() {
        super.init()
        if let front = NSWorkspace.shared.frontmostApplication { remember(front) }
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(appActivated(_:)),
                                                          name: NSWorkspace.didActivateApplicationNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(willQuit(_:)), name: NSApplication.willTerminateNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(screensChanged(_:)),
                                               name: NSApplication.didChangeScreenParametersNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(becameKey(_:)), name: NSWindow.didBecomeKeyNotification, object: nil)
        watchReport()
    }

    @objc private func appActivated(_ note: Notification) {
        if let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication { remember(app) }
    }

    /// O programa do laudo é o último usado que não é o IsiX nem o Finder.
    private func remember(_ app: NSRunningApplication) {
        guard app.processIdentifier != ProcessInfo.processInfo.processIdentifier, app.activationPolicy == .regular,
              app.bundleIdentifier != "com.apple.finder" else { return }
        previousApp = app
    }

    // MARK: o laudo no outro monitor

    private func watchReport() {
        NotificationCenter.default.addObserver(self, selector: #selector(willComeForward(_:)), name: NSApplication.willBecomeActiveNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(cameForward(_:)), name: NSApplication.didBecomeActiveNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(wentBack(_:)), name: NSApplication.didResignActiveNotification, object: nil)
        NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]) { [weak self] event in
            Self.clearOldTurns()
            if let self, let window = event.window, window.level == .normal {
                if event.type == .leftMouseDown, Self.isOnSeriesOfList(event, window) { self.seriesClickedAt = Date() }
                if self.report == nil {
                    self.clickedWindow = window
                    self.clickedAt = ProcessInfo.processInfo.systemUptime
                } else {
                    self.clicked(window)
                }
            }
            return event
        }
    }

    /// Com outro programa na frente, a janela que o IsiX ativa depois de um comando fica marcada como a ativa, e o macOS não tira a marca da
    /// que era antes. Um clique nesta não faria nada, e as teclas continuariam valendo para a outra série.
    private static func clearOldTurns() {
        for window in NSApp.windows {
            if window.isKeyWindow, window !== NSApp.keyWindow { window.resignKey() }
            if window.isMainWindow, window !== NSApp.mainWindow { window.resignMain() }
        }
    }

    /// O clique foi na miniatura de uma série, na lista de exames, ou na linha dela em um exame aberto na lista?
    private static func isOnSeriesOfList(_ event: NSEvent, _ window: NSWindow) -> Bool {
        guard window === (browser as? NSWindowController)?.window, let content = window.contentView else { return false }
        let spot = event.locationInWindow
        var view = content.hitTest(content.superview?.convert(spot, from: nil) ?? spot)
        while let here = view {
            if String(describing: type(of: here)).contains("BrowserMatrix") { return true }
            if let list = here as? NSOutlineView {
                let row = list.row(at: list.convert(spot, from: nil))
                return row >= 0 && list.level(forRow: row) > 0
            }
            view = here.superview
        }
        return false
    }

    /// A cada aviso do macOS, e são pelo menos dois, o IsiX pede todas as janelas dele: só no primeiro elas ainda estão no lugar.
    @objc private func willComeForward(_ note: Notification) {
        guard report == nil else { return uncover(lowered) }
        let order = windowsInSight
        report = reportScreen(order)
        let now = ProcessInfo.processInfo.systemUptime
        weighAnchor(isAlone: !order.contains(where: \.isOurs) && now - returnedAt > 1)
        // Ao concluir, o IsiX vem para a frente por um instante, por conta do próprio complemento.
        if now - returnedAt > 1 { uncover([]) }
        // Com o IsiX ocupado (um exame que ainda abre), o aviso demora.
        if let clickedWindow, now - clickedAt < 5 { clicked(clickedWindow) }
        clickedWindow = nil
    }

    @objc private func cameForward(_ note: Notification) { Self.clearOldTurns() }

    @objc private func wentBack(_ note: Notification) {
        report = nil
        clickedWindow = nil
        castAnchor()
    }

    private func clicked(_ window: NSWindow) {
        let screen = ScreenOrder.screen(of: window.frame, among: Self.monitors.map(\.frame))
        uncover(report?.clicked(window.windowNumber, on: screen) ?? [])
    }

    func uncoverReport() { uncover(report?.opened() ?? []) }

    /// Põe estas janelas embaixo do laudo, e de novo enquanto os pedidos atrasados do IsiX as trouxerem para a frente.
    private func uncover(_ places: [ReportScreen.Place]) {
        uncovering?.cancel()
        lowered = places
        guard !places.isEmpty else { return }
        Self.lower(places)
        uncovering = Task { @MainActor in
            // Um quadro da tela por vez, enquanto o macOS ainda manda os avisos; depois, só por garantia.
            for pause in Array(repeating: 16, count: 50) + [200, 500, 1000] {
                try? await Task.sleep(nanoseconds: UInt64(pause) * 1_000_000)
                guard !Task.isCancelled else { return }
                Self.lower(places)
            }
        }
    }

    private func reportScreen(_ order: [ScreenWindow]) -> ReportScreen {
        ReportScreen(order: order, images: Self.monitors.map { Self.area($0) ?? .null })
    }
    private var windowsInSight: [ScreenWindow] { Self.windowsOnScreen.filter { $0.number != anchor?.windowNumber } }

    private static func lower(_ places: [ReportScreen.Place]) {
        let order = windowsOnScreen.map(\.number)
        for place in places {
            guard let mine = order.firstIndex(of: place.window), let cover = order.firstIndex(of: place.under), mine < cover else { continue }
            NSApp.window(withWindowNumber: place.window)?.order(.below, relativeTo: place.under)
        }
    }

    /// As janelas à mostra de todos os programas, da frente para trás. Para dizer onde estão, o macOS não pede permissão nenhuma.
    private static var windowsOnScreen: [ScreenWindow] { windows(at: .normalWindow) }
    private static func windows(at level: CGWindowLevelKey) -> [ScreenWindow] {
        let all = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        let mine = ProcessInfo.processInfo.processIdentifier, layer = Int(CGWindowLevelForKey(level))
        return all.compactMap { info in
            guard info[kCGWindowLayer as String] as? Int == layer, let number = info[kCGWindowNumber as String] as? Int,
                  let owner = info[kCGWindowOwnerPID as String] as? pid_t, let bounds = info[kCGWindowBounds as String] as? NSDictionary,
                  let frame = CGRect(dictionaryRepresentation: bounds) else { return nil }
            // A janela transparente de outro programa não cobre nada.
            if owner != mine, info[kCGWindowAlpha as String] as? Double == 0 { return nil }
            return ScreenWindow(number: number, isOurs: owner == mine, frame: frame)
        }
    }

    // MARK: o laudo em tela cheia

    /// A janela da lista de exames, se não está fechada nem no Dock.
    private static var openList: NSWindow? {
        guard let list = (browser as? NSWindowController)?.window, list.isVisible, !list.isMiniaturized else { return nil }
        return list
    }

    private func castAnchor() {
        anchor?.orderOut(nil)
        anchor = nil
        guard let list = Self.openList, let spot = HiddenList.anchor(list: list.frame, images: Self.monitors.map(\.frame)) else { return }
        let window = NSWindow(contentRect: NSRect(origin: spot, size: NSSize(width: 1, height: 1)), styleMask: .borderless, backing: .buffered,
                              defer: false)
        window.isReleasedWhenClosed = false
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.ignoresMouseEvents = true
        window.isExcludedFromWindowsMenu = true
        window.collectionBehavior = .ignoresCycle
        window.orderFrontRegardless()
        anchor = window
    }

    /// O IsiX vem para a frente. `isAlone`: sem nenhuma janela dele à mostra. Se foi o usuário que o chamou, é para ver a lista.
    private func weighAnchor(isAlone: Bool) {
        guard let anchor else { return }
        if isAlone, HiddenList.isCalled(sinceClick: Self.sinceClick, sinceKey: min(Self.sinceKey, Self.seconds(since: .flagsChanged)),
                                        isOnDock: Self.isOnDock) {
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 100_000_000)
                Self.openList?.makeKeyAndOrderFront(nil)
            }
        }
        // Depois de decidida a troca, ela não serve mais; com ela, um clique no Dock não reabriria a lista fechada.
        Task { @MainActor [weak self, weak anchor] in
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            guard let self, let anchor, self.anchor === anchor else { return }
            anchor.orderOut(nil)
            self.anchor = nil
        }
    }

    /// À mostra, o Dock é uma janela do tamanho do monitor; escondido, não está na lista.
    private static var isOnDock: Bool {
        guard let point = CGEvent(source: nil)?.location else { return false }
        let dock = UserDefaults(suiteName: "com.apple.dock"), plain = dock?.double(forKey: "tilesize") ?? 0
        let large = dock?.bool(forKey: "magnification") == true ? dock?.double(forKey: "largesize") ?? 0 : 0
        return HiddenList.isOnDock(point, docks: windows(at: .dockWindow).map(\.frame), side: dock?.string(forKey: "orientation") ?? "bottom",
                                   tile: max(plain > 0 ? plain : 64, large))
    }

    /// O lugar de um monitor nas medidas de `windowsOnScreen`, em que a altura cresce para baixo.
    private static func area(_ screen: NSScreen) -> CGRect? {
        (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID).map(CGDisplayBounds)
    }

    /// O monitor em que saem os avisos e os painéis: o das imagens. Por cima do laudo, só se não há outro.
    static var noticeScreen: NSScreen? {
        let all = NSScreen.screens, frames = all.map(\.frame)
        let images = NSApp.orderedWindows.filter { $0.isVisible && !$0.isMiniaturized && (place(of: $0) != nil || isReconstruction($0)) }
            .compactMap { ScreenOrder.screen(of: $0.frame, among: frames) }
        let chosen = NoticeScreen.choose(images: images, all: monitors.compactMap { all.firstIndex(of: $0) },
                                         report: NSApp.isActive ? nil : NSScreen.main.flatMap { all.firstIndex(of: $0) })
        return chosen.map { all[$0] } ?? NSScreen.main
    }

    // MARK: lugar do painel fixo

    private static let reservedKey = "NeuroLaudoAreaDaTela"
    /// A área das imagens mudou depois de `keepLayout`: os lugares guardados não servem mais.
    private var isAreaNew = false
    /// O lugar que o painel ocupa agora.
    private var panelPlace: CGRect?

    /// Muda a área do menu Visualizador 2D › Área da tela. A escolha que o usuário fez ali fica guardada, também se o IsiX cair, e volta
    /// quando o painel sai ou o IsiX é encerrado.
    func makeRoom(beside panel: CGRect?) -> Bool {
        let before = panelPlace
        panelPlace = panel
        let name = NSSelectorFromString("identifierForScreen:"), read = NSSelectorFromString("fractionsForScreen:"),
            write = NSSelectorFromString("setFractions:forScreen:")
        guard let area = NSClassFromString("HorosTilingArea") as? NSObject.Type,
              [name, read, write].allSatisfy({ area.responds(to: $0) }) else { return false }
        var reserved = UserDefaults.standard.dictionary(forKey: Self.reservedKey) as? [String: [Double]] ?? [:]
        var isChanged = false
        for screen in NSScreen.screens {
            guard let id = area.perform(name, with: screen)?.takeUnretainedValue() as? String, !id.isEmpty else { continue }
            let stored = area.perform(read, with: screen)?.takeUnretainedValue() as? [String: NSNumber] ?? [:]
            let current = ScreenFractions(values: stored.mapValues(\.doubleValue))
            let plan = PanelRoom.plan(visible: screen.visibleFrame, current: current, before: reserved[id].flatMap(ScreenReservation.init(numbers:)),
                                      panel: panel)
            reserved[id] = plan.reservation?.numbers
            guard !plan.area.isClose(to: current) else { continue }
            // Para a tela inteira, o IsiX não guarda nada.
            let fractions: NSDictionary? = plan.area.isWhole ? nil : plan.area.values as NSDictionary
            _ = area.perform(write, with: fractions, with: screen)
            isChanged = true
        }
        UserDefaults.standard.set(reserved.isEmpty ? nil : reserved, forKey: Self.reservedKey)
        guard isChanged else { return false }
        isAreaNew = true
        // Os MPR também: o IsiX os abre na parte útil do monitor inteiro, e não na área das imagens.
        for screen in NSScreen.screens {
            let old = Self.planesRoom(screen, beside: before), new = Self.planesRoom(screen, beside: panel)
            guard old != new else { continue }
            for window in Self.planesShown where Self.isPlaced(window.frame, old) { window.setFrame(new, display: true) }
            planesKept = planesKept.map { Self.isPlaced($0.frame, old) ? ($0.window, new) : $0 }
        }
        // Como faz o menu do IsiX: a barra de ferramentas e a coluna das miniaturas também mudam de lugar. Sem imagem na tela,
        // elas já aparecem no lugar novo com o próximo exame.
        if !shown.isEmpty { NotificationCenter.default.post(name: NSApplication.didChangeScreenParametersNotification, object: NSApp) }
        return true
    }

    /// O lugar de um MPR em um monitor.
    private static func planesRoom(_ screen: NSScreen, beside panel: CGRect?) -> NSRect {
        panel.flatMap { PanelRoom.area(screen.visibleFrame, beside: $0) } ?? screen.visibleFrame
    }

    /// Com o painel fixo à mostra, o MPR que acabou de abrir vai para o lado dele.
    private func putBesidePanel(_ window: NSWindow) {
        guard panelPlace != nil, let screen = window.screen, Self.isPlaced(window.frame, screen.visibleFrame) else { return }
        let room = Self.planesRoom(screen, beside: panelPlace)
        if room != screen.visibleFrame { window.setFrame(room, display: true) }
    }

    @objc private func willQuit(_ note: Notification) { _ = makeRoom(beside: nil) }

    /// O usuário escolheu outra área no menu, ou um monitor entrou ou saiu. O IsiX avisa antes de arrumar as janelas: o lugar do
    /// painel é descontado da área nova a tempo.
    @objc private func screensChanged(_ note: Notification) {
        _ = makeRoom(beside: panelPlace)
        if !NSApp.isActive { castAnchor() }
    }

    // MARK: transferências do PACS

    /// O IsiX guarda aqui o andamento de cada exame que está buscando; é o que ele escreve sobre a imagem («Recebendo…»).
    private static let transferChange = Notification.Name("HorosRetrieveViewingStateDidChange")
    /// 0 à espera da primeira imagem, 1 recebendo; os outros números são de transferência acabada.
    private static let runningPhases = 0...1

    /// O próprio IsiX que está aberto recebe o link, mesmo que haja outra cópia dele ou o OsiriX no Mac.
    func retrieve(_ study: String, from server: String) {
        guard let link = RetrieveLink.url(study: study, server: server) else { return }
        let options = NSWorkspace.OpenConfiguration()
        options.activates = false
        NSWorkspace.shared.open([link], withApplicationAt: Bundle.main.bundleURL, configuration: options)
    }

    func transfer(of study: String) -> Transfer? {
        let shared = NSSelectorFromString("shared"), state = NSSelectorFromString("stateForStudyUID:seriesUID:")
        guard let type = NSClassFromString("HorosRetrieveViewing") as? NSObject.Type, type.responds(to: shared),
              let center = type.perform(shared)?.takeUnretainedValue() as? NSObject, center.responds(to: state),
              let found = center.perform(state, with: study, with: "")?.takeUnretainedValue() as? NSObject,
              let phase = Self.number(found, "phase"), let expected = Self.number(found, "expectedCount") else { return nil }
        return Transfer(isRunning: Self.runningPhases.contains(Int(phase)), expected: Int(expected))
    }

    /// A janela da busca automática existe (o usuário a abriu, ou o IsiX a religou ao abrir) e uma das buscas traz exames.
    var fetchesAlone: Bool {
        let current = NSSelectorFromString("currentAutoQueryController")
        guard let type = NSClassFromString("QueryController") as? NSObject.Type, type.responds(to: current),
              type.perform(current)?.takeUnretainedValue() != nil else { return false }
        return AutomaticFetch.brings(UserDefaults.standard.array(forKey: AutomaticFetch.settingsKey))
    }

    func watchTransfers(_ handler: (@MainActor @Sendable (String) -> Void)?) {
        NotificationCenter.default.removeObserver(self, name: Self.transferChange, object: nil)
        onTransfer = handler
        guard handler != nil else { return }
        NotificationCenter.default.addObserver(self, selector: #selector(transferChanged(_:)), name: Self.transferChange, object: nil)
    }

    @objc private func transferChanged(_ note: Notification) {
        if let study = note.object as? String { onTransfer?(study) }
    }

    // MARK: janelas

    private static let studySelector = NSSelectorFromString("studyInstanceUID")
    private static let seriesSelector = NSSelectorFromString("currentSeries")

    /// O texto de uma propriedade de um objeto do IsiX, se ele a tiver.
    private static func text(_ object: NSObject, _ key: String) -> String? {
        guard object.responds(to: NSSelectorFromString(key)) else { return nil }
        return object.value(forKey: key) as? String
    }

    private static func place(of window: NSWindow) -> SeriesPlace? {
        guard let controller = window.windowController, controller.responds(to: studySelector), controller.responds(to: seriesSelector),
              let study = controller.perform(studySelector)?.takeUnretainedValue() as? String else { return nil }
        let series = controller.perform(seriesSelector)?.takeUnretainedValue() as? NSObject
        return SeriesPlace(study: study, series: series.flatMap { text($0, "seriesDICOMUID") ?? text($0, "seriesInstanceUID") } ?? "")
    }

    /// As janelas de imagem à mostra, da frente para trás.
    private var shown: [Shown] {
        NSApp.orderedWindows.compactMap { window in
            guard window.isVisible, !window.isMiniaturized, let place = Self.place(of: window) else { return nil }
            return Shown(window: window, place: place)
        }
    }

    /// Os monitores em que o IsiX põe imagens, na ordem em que ele os enche: por ela se sabe onde cada série vai cair.
    private static var monitors: [NSScreen] {
        let shared = NSSelectorFromString("sharedAppController"), chosen = NSSelectorFromString("viewerScreens")
        if let type = NSClassFromString("AppController") as? NSObject.Type, type.responds(to: shared),
           let app = type.perform(shared)?.takeUnretainedValue() as? NSObject, app.responds(to: chosen),
           let screens = app.perform(chosen)?.takeUnretainedValue() as? [NSScreen], !screens.isEmpty { return screens }
        return NSScreen.screens.sorted { $0.frame.midX < $1.frame.midX }
    }

    var imageScreens: Int { Self.monitors.count }

    /// Os lugares das janelas na ordem de leitura, monitor por monitor.
    private static func reading(_ frames: [NSRect]) -> [Int] {
        // Uma janela que o usuário levou para um monitor sem imagens vem por último.
        let screens = monitors, places = screens.map(\.frame)
        return ScreenOrder.reading(frames.map { (screen: ScreenOrder.screen(of: $0, among: places) ?? screens.count, frame: $0) })
    }

    var placesInReadingOrder: [SeriesPlace] {
        let windows = shown
        return Self.reading(windows.map(\.window.frame)).map { windows[$0].place }
    }

    func window(number: Int) -> NSWindow? { NSApp.window(withWindowNumber: number) }

    /// Com outro programa na frente o IsiX não tem janela ativa: vale a ordem delas, sem contar avisos e painel.
    var isReconstructionInFront: Bool { reconstructionInFront != nil }

    private var reconstructionInFront: NSWindow? {
        for window in NSApp.orderedWindows where window.isVisible && !window.isMiniaturized {
            if Self.isReconstruction(window) { return window }
            if Self.place(of: window) != nil { return nil }
        }
        return nil
    }

    private static func isReconstruction(_ window: NSWindow) -> Bool {
        guard let controller = window.windowController else { return false }
        let name = String(describing: type(of: controller))
        return name.contains("MPR") || name.contains("CPR")
    }

    private static func isOrthogonal(_ window: NSWindow) -> Bool {
        window.windowController.map { String(describing: type(of: $0)).contains("Orthogonal") } ?? false
    }

    /// Quantos pixels tem um ponto da tela na janela de MPR que está sendo desenhada. O IsiX não diz qual é, e a janela principal não serve:
    /// com o Laudite na frente ela não existe. Com MPR em telas de escalas diferentes, é a que tem uma imagem do tamanho do desenho.
    static func reconstructionScale(drawing size: CGSize) -> CGFloat? {
        let windows = NSApp.windows.filter { $0.isVisible && isReconstruction($0) }
        guard let one = windows.first else { return nil }
        guard windows.contains(where: { $0.backingScaleFactor != one.backingScaleFactor }) else { return one.backingScaleFactor }
        func shows(_ view: NSView) -> Bool {
            let own = view.convertToBacking(view.bounds).size
            return (abs(own.width - size.width) < 2 && abs(own.height - size.height) < 2) || view.subviews.contains { shows($0) }
        }
        return (windows.first { window in window.contentView.map { shows($0) } ?? false } ?? one).backingScaleFactor
    }

    var isDatabaseInFront: Bool {
        guard let front = NSApp.mainWindow ?? NSApp.keyWindow else { return false }
        return front.windowController.map { String(describing: type(of: $0)) }?.contains("Browser") ?? false
    }

    /// O item de menu do IsiX com esta ação, em qualquer nível.
    private static func menuItem(_ action: String, in menu: NSMenu? = NSApp.mainMenu) -> NSMenuItem? {
        let selector = NSSelectorFromString(action)
        for item in menu?.items ?? [] {
            if item.action == selector { return item }
            if let found = item.submenu.flatMap({ menuItem(action, in: $0) }) { return found }
        }
        return nil
    }

    /// Aciona um comando de menu do IsiX, com o alvo que o menu dele usa.
    @discardableResult
    private func send(_ action: String) -> Bool {
        NSApp.sendAction(NSSelectorFromString(action), to: Self.menuItem(action)?.target, from: nil)
    }

    /// Repete `apply` por dois segundos e meio: o IsiX arruma as janelas e acerta o zoom de novo logo depois de abrir, trocar ou
    /// fechar uma. Para se o usuário já está mexendo na imagem com o mouse.
    private func settle(_ apply: @escaping @MainActor () -> Void) {
        stopSettling()
        settlement = apply
        apply()
        keepTurn()
        settling = Task { @MainActor [weak self] in
            for _ in 0..<8 {
                try? await Task.sleep(nanoseconds: 300_000_000)
                guard !Task.isCancelled else { return }
                guard NSEvent.pressedMouseButtons == 0 else { break }
                apply()
                self?.keepTurn()
            }
            self?.settlement = nil
        }
    }

    private func stopSettling() {
        settling?.cancel()
        settlement = nil
    }

    /// Com outro programa na frente (o Laudite), o IsiX não tem janela ativa e, ao arrumar, passa a vez à última que pôs no lugar: a
    /// tecla seguinte valeria para outra série. Ali nenhum clique muda a ordem das janelas do IsiX, e a vez volta a quem a tinha.
    private func keepTurn() {
        guard !NSApp.isActive, let leading, leading.isVisible,
              let front = NSApp.orderedWindows.first(where: { $0.isVisible && Self.place(of: $0) != nil }), front !== leading else { return }
        leading.makeKeyAndOrderFront(nil)
    }

    /// As janelas por cima da lista de exames, arrumadas pelo IsiX, com a da série `focus` ativa.
    private func arrange(focus: SeriesPlace?, order: [SeriesPlace] = []) {
        stopSettling()
        let windows = shown
        guard let first = windows.first(where: { focus != nil && $0.place == focus }) ?? windows.first else { return }
        // Da última para a primeira: a que estava na frente continua na frente.
        for item in windows.reversed() { item.window.orderFront(nil) }
        first.window.makeKeyAndOrderFront(nil)
        hold(first.window, among: windows.map(\.window))
        if !order.isEmpty { Self.line(up: windows, by: order, on: first.window.screen) }
        send("tileWindows:")
    }

    // MARK: janela ativa com dois monitores

    /// Esta janela continua ativa depois do arranjo.
    private func hold(_ window: NSWindow, among windows: [NSWindow]) {
        leading = window
        arranged = Set(windows.map(\.windowNumber))
        lead = LeadWindow(since: ProcessInfo.processInfo.systemUptime)
    }

    /// A vez volta depois que os avisos atrasados do macOS passaram; antes, eles a tirariam de novo.
    @objc private func becameKey(_ note: Notification) {
        guard let window = note.object as? NSWindow else { return }
        if Self.isReconstruction(window) { putBesidePanel(window) }
        guard isStray(window) else {
            // Ao concluir, o próprio complemento chama a lista, e ela fica embaixo do laudo.
            guard ProcessInfo.processInfo.systemUptime - returnedAt > 1,
                  let place = report?.called(window.windowNumber, sinceAction: min(Self.sinceClick, Self.sinceKey)) else { return }
            uncover(lowered.filter { $0.screen != place.screen })
            // Ao fechar a última imagem, a lista passa a ser a ativa: não pode ficar escondida atrás do laudo.
            window.orderFront(nil)
            return
        }
        Task { @MainActor [weak self, weak window] in
            try? await Task.sleep(nanoseconds: 150_000_000)
            guard let self, let window, self.isStray(window) else { return }
            self.lead?.returns += 1
            self.leading?.makeKeyAndOrderFront(nil)
        }
    }

    private func isStray(_ window: NSWindow) -> Bool {
        // Um MPR cobre as séries do mesmo monitor: nenhuma delas pode tomar a vez dele.
        guard let lead, let leading, leading.isVisible, window !== leading, arranged.contains(window.windowNumber),
              window.screen !== leading.screen || Self.isReconstruction(leading) else { return false }
        let now = ProcessInfo.processInfo.systemUptime
        let shortcut = NSApp.currentEvent.flatMap { event in
            event.type == .keyDown && event.modifierFlags.contains(.command) ? now - event.timestamp : nil
        }
        return lead.isStray(now: now, sinceClick: Self.sinceClick, sinceShortcut: shortcut)
    }

    /// Há quantos segundos o usuário clicou, em qualquer programa.
    private static var sinceClick: Double {
        [CGEventType.leftMouseDown, .rightMouseDown, .otherMouseDown].map { seconds(since: $0) }.min() ?? .infinity
    }
    private static var sinceKey: Double { seconds(since: .keyDown) }
    private static func seconds(since type: CGEventType) -> Double {
        CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: type)
    }

    /// Enfileira as janelas na ordem pedida. O IsiX dá os lugares pela posição em que as encontra, e a cada série que abre
    /// ele arruma de novo: sem isto, a mesma sequência cai em um lugar diferente a cada exame.
    private static func line(up windows: [Shown], by order: [SeriesPlace], on screen: NSScreen?) {
        guard windows.count > 1, let area = screen?.visibleFrame else { return }
        let ranked = windows.map { item in (rank: order.firstIndex(of: item.place) ?? order.count, window: item.window) }
            .sorted { ($0.rank, $0.window.windowNumber) < ($1.rank, $1.window.windowNumber) }
        for (index, item) in ranked.enumerated() {
            item.window.setFrame(NSRect(x: area.minX + CGFloat(index) * 12, y: area.minY, width: 500, height: 500), display: false)
        }
    }

    func tile(focus: SeriesPlace?, order: [SeriesPlace]) {
        // Arrumadas de novo, todas as séries têm o seu lugar.
        tucked = []
        arrange(focus: focus, order: order)
        // Mudar o tamanho da janela multiplica o zoom, e o de várias séries abertas de uma vez sai ao acaso: a cabeça fica cortada
        // ou pequena. Depois que as janelas param, o IsiX enquadra de novo, como quando abre uma série.
        framed = []
        settle { [weak self] in
            guard let self else { return }
            let windows = self.shown.map(\.window), frames = windows.map(\.frame)
            if frames != self.framed {
                self.framed = frames
                Self.frame(windows)
            } else {
                for window in windows where Self.isZoomAbsurd(window) { Self.fit(window) }
            }
        }
    }

    // MARK: zoom

    /// A vista da imagem de uma janela, se ela tem zoom.
    private static func image(_ window: NSWindow) -> NSView? {
        let selector = NSSelectorFromString("imageView")
        guard let controller = window.windowController, controller.responds(to: selector),
              let view = controller.perform(selector)?.takeUnretainedValue() as? NSView,
              ["scaleValue", "origin"].allSatisfy({ view.responds(to: NSSelectorFromString($0)) }) else { return nil }
        return view
    }

    private static func number(_ object: NSObject, _ key: String) -> Double? {
        guard object.responds(to: NSSelectorFromString(key)) else { return nil }
        return (object.value(forKey: key) as? NSNumber)?.doubleValue
    }

    /// Quantas vezes a imagem está maior do que inteira na janela.
    private static func magnification(_ window: NSWindow) -> Double? {
        guard let view = image(window), view.responds(to: NSSelectorFromString("curDCM")), let pixels = view.value(forKey: "curDCM") as? NSObject,
              let width = number(pixels, "pwidth"), let height = number(pixels, "pheight"), let scale = number(view, "scaleValue"),
              width > 0, height > 0 else { return nil }
        let size = view.convertToBacking(view.bounds).size, ratio = number(pixels, "pixelRatio") ?? 1
        let whole = min(Double(size.width) / width, Double(size.height) / (height * (ratio > 0 ? ratio : 1)))
        return whole > 0 ? scale / whole : nil
    }

    /// O IsiX amplia no máximo 3 vezes ao enquadrar: fora disso, o zoom se perdeu.
    private static func isZoomAbsurd(_ window: NSWindow) -> Bool { magnification(window).map { !(0.7...3.2).contains($0) } ?? false }

    /// O enquadramento que o IsiX faz ao abrir uma série: o que tem imagem ocupa a janela, na mesma escala em todas.
    private static func frame(_ windows: [NSWindow]) {
        let selector = NSSelectorFromString("requestOpeningScaleToFit")
        for controller in windows.compactMap(\.windowController) where controller.responds(to: selector) { controller.perform(selector) }
    }

    /// A imagem inteira na janela.
    private static func fit(_ window: NSWindow) {
        let selector = NSSelectorFromString("scaleToFit")
        if let view = image(window), view.responds(to: selector) { view.perform(selector) }
    }

    /// As duas imagens inteiras e na mesma escala em milímetros. O zoom é conferido, e não só ajustado uma vez: o IsiX o
    /// muda quando a janela muda de tamanho, às vezes só ao desenhar.
    private static func match(_ left: NSWindow, _ right: NSWindow) {
        for window in [left, right] {
            if let times = magnification(window), times < 0.8 || times > 1.25 { fit(window) }
        }
        if let times = magnification(left), abs(times - 1) > 0.02 { fit(left) }
        guard let one = image(left), let other = image(right), let scale = number(one, "scaleValue"), let now = number(other, "scaleValue"),
              let spacing = pixelSpacing(one), let otherSpacing = pixelSpacing(other) else { return }
        // Em telas de escalas diferentes (uma Retina e uma comum), o mesmo zoom daria tamanhos diferentes.
        let target = scale / spacing * otherSpacing * Double(right.backingScaleFactor / left.backingScaleFactor)
        if abs(now - target) > 0.01 * target { other.setValue(target, forKey: "scaleValue") }
    }

    private static func pixelSpacing(_ view: NSView) -> Double? {
        guard view.responds(to: NSSelectorFromString("curDCM")), let pixels = view.value(forKey: "curDCM") as? NSObject,
              let spacing = number(pixels, "pixelSpacingX"), spacing > 0 else { return nil }
        return spacing
    }

    // MARK: par com o exame anterior

    /// Uma janela como estava antes do par.
    private struct Kept {
        var window: NSWindow
        var frame: NSRect
        var place: SeriesPlace
        var scale: Double?
        var origin: NSValue?
    }

    private var kept: [Kept] = []
    /// O MPR que estava na frente das séries quando a comparação foi pedida.
    private weak var coveredReconstruction: NSWindow?
    /// As séries abertas só para o MPR, cada uma atrás de outra, no mesmo lugar.
    private var tucked: [(window: NSWindow, front: NSWindow)] = []
    /// Os monitores em que o laudo cobria mais de um quarto das imagens quando a comparação foi pedida.
    private var underReport: [NSRect] = []

    func keepLayout() {
        isAreaNew = false
        coveredReconstruction = reconstructionInFront
        let order = windowsInSight
        underReport = Self.monitors.filter { Self.isCovered($0, in: order) }.map(\.frame)
        kept = shown.map(Self.asItIs)
    }

    /// O laudo cobre mais de um quarto das imagens deste monitor?
    private static func isCovered(_ screen: NSScreen, in order: [ScreenWindow]) -> Bool {
        area(screen).map { ScreenWindow.hidden($0, behind: order) > 0.25 } ?? false
    }

    private static func asItIs(_ item: Shown) -> Kept {
        let view = image(item.window)
        return Kept(window: item.window, frame: item.window.frame, place: item.place, scale: view.flatMap { number($0, "scaleValue") },
                    origin: view?.value(forKey: "origin") as? NSValue)
    }

    func restoreLayout(focus: SeriesPlace?) -> Bool {
        stopSettling()
        let windows = shown, before = kept.filter { item in windows.contains { $0.window === item.window } }
        kept = []
        // As que `opening(behind:)` abriu durante a comparação continuam atrás das outras.
        let behind = tucked.filter { item in !before.contains { $0.window === item.window } && windows.contains { $0.window === item.window } }
        guard !before.isEmpty, windows.count == before.count + behind.count else { return false }
        let front = (windows.first { focus != nil && $0.place == focus } ?? windows[0]).window
        for item in before where Self.place(of: item.window) != item.place { load(item.place.series, into: item.window) }
        // O MPR de onde se pediu a comparação, ou o que se abriu por cima dela, volta a cobrir as séries, e a vez é dele: o IsiX ainda arruma
        // as séries 0,3 s depois de fechar a janela do exame anterior, e as traz para a frente (`isStray`, `keepTurn`).
        let reconstruction = reconstructionInFront ?? coveredReconstruction.flatMap { $0.isVisible && !$0.isMiniaturized ? $0 : nil }
        defer {
            if let reconstruction {
                hold(reconstruction, among: windows.map(\.window))
                reconstruction.makeKeyAndOrderFront(nil)
            }
        }
        if isAreaNew {
            // O painel apareceu ou saiu enquanto o par estava à mostra: as mesmas séries, na mesma ordem, na área de agora.
            tile(focus: Self.place(of: front), order: Self.reading(before.map(\.frame)).map { before[$0].place })
            return true
        }
        // Arruma já, no lugar da arrumação que o IsiX marcou ao fechar a janela do exame anterior.
        front.makeKeyAndOrderFront(nil)
        hold(front, among: windows.map(\.window))
        send("tileWindows:")
        settle {
            // O IsiX muda o zoom quando a janela muda de tamanho, às vezes só ao desenhar, e o zoom do par passa para as outras
            // janelas do mesmo plano: por isso o zoom é conferido em todas as vezes, e não só quando a janela saiu do lugar.
            before.forEach(Self.putBack)
            // Duas no mesmo lugar: a que estava por baixo continua por baixo.
            for (index, item) in before.enumerated() {
                if let over = before[..<index].first(where: { $0.frame == item.frame }) { Self.tuck(item.window, behind: over.window) }
            }
            for item in behind { Self.tuck(item.window, behind: item.front) }
        }
        return true
    }

    /// A janela como estava em `keepLayout`: o lugar e o zoom.
    private static func putBack(_ item: Kept) {
        guard item.window.isVisible else { return }
        if item.window.frame != item.frame { item.window.setFrame(item.frame, display: true) }
        guard let view = image(item.window), let scale = item.scale, scale > 0,
              let now = number(view, "scaleValue"), abs(now - scale) > 0.005 * scale else { return }
        view.setValue(scale, forKey: "scaleValue")
        if let origin = item.origin { view.setValue(origin, forKey: "origin") }
    }

    func pair(_ current: SeriesPlace, with prior: SeriesPlace) -> Bool {
        // Com a área de antes: se ela mudou, o que se guardou não serve mais.
        let before = isAreaNew ? [] : kept
        // A comparação que já estava na tela, com um MPR aberto depois por cima dela.
        if coveredReconstruction?.isVisible != true { coveredReconstruction = reconstructionInFront.flatMap { Self.isLost($0) ? nil : $0 } }
        // Com imagens em dois monitores, a arrumação do IsiX pode levar a série para o outro.
        let own = shown.first { $0.place == current }?.window.frame
        arrange(focus: current)
        let windows = shown, screens = Self.monitors.map(\.frame)
        guard let left = windows.first(where: { $0.place == current })?.window,
              let right = windows.first(where: { $0.place == prior })?.window, left !== right else { return false }
        // O lugar das imagens em cada monitor: o que o IsiX acabou de usar.
        var areas: [(screen: Int, frame: NSRect)] = []
        for item in windows {
            guard let screen = ScreenOrder.screen(of: item.window.frame, among: screens) else { continue }
            if let known = areas.firstIndex(where: { $0.screen == screen }) {
                areas[known].frame = areas[known].frame.union(item.window.frame)
            } else {
                areas.append((screen, item.window.frame))
            }
        }
        areas.sort { $0.screen < $1.screen }
        if areas.isEmpty { areas = [(0, left.frame)] }
        let read = ScreenOrder.screen(of: before.first { $0.window === left }?.frame ?? own ?? left.frame, among: screens)
        let room = PairRoom.frames(areas: areas.map(\.frame), home: areas.firstIndex { $0.screen == read } ?? 0,
                                   hidden: Set(areas.indices.filter { underReport.contains(screens[areas[$0].screen]) }))
        // Ao abrir a janela do exame anterior, o IsiX repartiu as outras entre os monitores: as que não ficam atrás do par voltam ao lugar.
        let taken = room.screens.map { areas[$0].screen }
        let others = before.filter { item in
            guard item.window !== left, item.window !== right, let screen = ScreenOrder.screen(of: item.frame, among: screens) else { return false }
            return !taken.contains(screen)
        }
        settle { [weak left, weak right] in
            guard let left, let right, left.isVisible, right.isVisible else { return }
            others.forEach(Self.putBack)
            if !Self.isPlaced(left.frame, room.current) || !Self.isPlaced(right.frame, room.prior) {
                right.setFrame(room.prior, display: true)
                left.setFrame(room.current, display: true)
                right.orderFront(nil)
                left.makeKeyAndOrderFront(nil)
            }
            Self.match(left, right)
        }
        return true
    }

    // MARK: MPR dos dois exames

    /// Os MPR que já estavam abertos, e o lugar de cada um, antes de o do outro exame abrir.
    private var planesKept: [(window: NSWindow, frame: NSRect)] = []

    /// Os MPR à mostra, da frente para trás.
    private static var planesShown: [NSWindow] { NSApp.orderedWindows.filter { $0.isVisible && !$0.isMiniaturized && isReconstruction($0) } }

    /// A série de que um MPR foi feito.
    private static func source(of window: NSWindow) -> SeriesPlace? {
        let viewer = "viewer2D"
        guard let controller = window.windowController, controller.responds(to: NSSelectorFromString(viewer)),
              let source = (controller.value(forKey: viewer) as? NSWindowController)?.window else { return nil }
        return place(of: source)
    }

    /// Abre o MPR de uma série, ou traz para a frente o que já está aberto.
    private func reconstruct(_ place: SeriesPlace) -> NSWindow? {
        let open = NSSelectorFromString("mprViewer:")
        guard let controller = shown.first(where: { $0.place == place })?.window.windowController, controller.responds(to: open) else { return nil }
        releaseKeys()
        controller.perform(open, with: nil)
        return Self.planesShown.first { Self.source(of: $0) == place }
    }

    func openPlanes(of place: SeriesPlace) -> Bool {
        let before = Self.planesShown.map { ($0, $0.frame) }
        guard reconstruct(place) != nil else { return false }
        planesKept = before
        return true
    }

    func showPlanes(of place: SeriesPlace, from pointed: SeriesPlace) -> Bool {
        // A série de que ele sai pode ter acabado de abrir: o lugar dela ainda se acerta, por trás.
        let pending = settlement, order = windowsInSight, home = shown.first { $0.place == pointed }?.window.screen
        guard let window = reconstruct(place) else { return false }
        let room = window.screen.map { Self.isCovered($0, in: order) } ?? false ? home.map { Self.planesRoom($0, beside: panelPlace) } : nil
        hold(window, among: shown.map(\.window))
        settle { [weak self, weak window] in
            pending?()
            guard let window, window.isVisible else { return }
            if let room { if !Self.isPlaced(window.frame, room) { window.setFrame(room, display: true) } } else { self?.putBesidePanel(window) }
            let front = NSApp.orderedWindows.first { $0.isVisible && $0.screen === window.screen && (Self.isReconstruction($0) || Self.place(of: $0) != nil) }
            if front !== window { window.makeKeyAndOrderFront(nil) }
        }
        return true
    }

    func opening(behind place: SeriesPlace, _ open: () throws -> IsiXViewer) rethrows -> IsiXViewer {
        let before = shown.map(Self.asItIs)
        let viewer = try open()
        guard let front = before.first(where: { $0.place == place }) else { return viewer }
        let new = shown.map(\.window).filter { window in !before.contains { $0.window === window } }
        tucked += new.map { ($0, front.window) }
        front.window.makeKeyAndOrderFront(nil)
        hold(front.window, among: before.map(\.window) + new)
        settle {
            before.forEach(Self.putBack)
            for window in new { Self.tuck(window, behind: front.window) }
        }
        return viewer
    }

    /// No lugar de outra janela e logo atrás dela.
    private static func tuck(_ window: NSWindow, behind front: NSWindow) {
        guard window.isVisible, front.isVisible else { return }
        if !isPlaced(window.frame, front.frame) {
            window.setFrame(front.frame, display: true)
            frame([window])
        } else if isZoomAbsurd(window) {
            fit(window)
        }
        window.order(.below, relativeTo: front.windowNumber)
    }

    func showSeries(_ places: [SeriesPlace]) {
        stopSettling()
        let windows = shown, covered = Self.planesShown.map(\.screen), wanted = places.compactMap { place in windows.first { $0.place == place }?.window }
        guard let first = wanted.first ?? windows.first?.window else { return }
        // Da última para a primeira: entre as outras, a ordem não muda. No outro monitor nada as cobre, ou é o laudo que está por cima.
        for item in windows.reversed() where covered.contains(where: { $0 === item.window.screen }) { item.window.orderFront(nil) }
        for window in wanted.reversed() { window.orderFront(nil) }
        first.makeKeyAndOrderFront(nil)
        hold(first, among: windows.map(\.window))
    }

    var sourceInFront: SeriesPlace? { reconstructionInFront.flatMap(Self.source) }

    var pointed: PointedImage? {
        let mouse = NSEvent.mouseLocation, convert = #selector(ImagePixels.pixel(at:))
        // Um aviso do complemento deixa o ponteiro passar; qualquer outra janela por cima da imagem a esconde.
        guard let window = NSApp.window(withWindowNumber: NSWindow.windowNumber(at: mouse, belowWindowWithWindowNumber: 0)), let place = Self.place(of: window),
              !Self.isReconstruction(window), let content = window.contentView, let frame = content.superview else { return nil }
        // Com a janela dividida, cada corte é uma vista.
        let point = window.convertPoint(fromScreen: mouse)
        var hit = content.hitTest(frame.convert(point, from: nil))
        while let view = hit, !view.responds(to: convert) { hit = view.superview }
        guard let view = hit else { return nil }
        let pixel = unsafeBitCast(view, to: ImagePixels.self).pixel(at: view.convert(point, from: nil))
        return PointedImage(place: place, slice: Self.number(view, "curImage").map { Int($0) },
                            pixel: IsiXPixelPoint(x: Double(pixel.x) - 0.5, y: Double(pixel.y) - 0.5))
    }

    func pairPlanes(_ current: SeriesPlace, with prior: SeriesPlace) -> Bool {
        let planes = Self.planesShown
        guard let left = planes.first(where: { Self.source(of: $0) == current }), let right = planes.first(where: { Self.source(of: $0) == prior }),
              left !== right else { return false }
        // O MPR ocupa a parte útil do monitor inteiro, e não a área das imagens: é assim que o IsiX o abre.
        let screens = Self.monitors, frames = screens.map(\.frame), read = planesKept.first?.frame ?? left.frame
        // Ao desfazer o par, é o MPR do exame atual que fica, no tamanho do que estava aberto.
        coveredReconstruction = left
        if !planesKept.contains(where: { $0.window === left }) { planesKept.append((left, read)) }
        let room = PairRoom.frames(areas: screens.map { Self.planesRoom($0, beside: panelPlace) }, home: ScreenOrder.screen(of: read, among: frames) ?? 0,
                                   hidden: Set(frames.indices.filter { underReport.contains(frames[$0]) }))
        // As duas séries ainda estão sendo postas lado a lado, atrás deles: é a elas que Y volta.
        let pending = settlement
        hold(left, among: shown.map(\.window) + [right])
        settle { [weak left, weak right] in
            pending?()
            guard let left, let right, left.isVisible, right.isVisible else { return }
            if !Self.isPlaced(left.frame, room.current) { left.setFrame(room.current, display: true) }
            if !Self.isPlaced(right.frame, room.prior) { right.setFrame(room.prior, display: true) }
            // O IsiX ainda arruma as séries, que passariam para a frente. Se os dois já estão na frente delas, fica a ordem em que o usuário os pôs.
            let front = NSApp.orderedWindows.filter { $0.isVisible && (Self.isReconstruction($0) || Self.place(of: $0) != nil) }.prefix(2)
            guard !front.contains(left) || !front.contains(right) else { return }
            right.orderFront(nil)
            left.makeKeyAndOrderFront(nil)
        }
        return true
    }

    func scale(of place: SeriesPlace) -> Double? {
        guard let window = shown.first(where: { $0.place == place })?.window, let view = Self.image(window), let spacing = Self.pixelSpacing(view),
              let scale = Self.number(view, "scaleValue"), scale > 0 else { return nil }
        // O zoom do IsiX conta os pontos da tela como ela os tem: dois para cada um na Retina.
        return spacing / scale * Double(window.backingScaleFactor)
    }

    func pairPlanes(_ current: SeriesPlace, withSeries prior: SeriesPlace, check: @escaping @MainActor @Sendable () -> Void) -> Bool {
        let windows = shown
        guard let planes = Self.planesShown.first(where: { Self.source(of: $0) == current }), let home = windows.first(where: { $0.place == current })?.window,
              let series = windows.first(where: { $0.place == prior })?.window else { return false }
        coveredReconstruction = planes
        if !planesKept.contains(where: { $0.window === planes }) { planesKept.append((planes, planes.frame)) }
        // As duas séries ainda estão sendo postas lado a lado, atrás dele: o lugar do MPR é o da série dele.
        let pending = settlement
        hold(planes, among: windows.map(\.window))
        settle { [weak planes, weak home, weak series] in
            pending?()
            guard let planes, let home, let series, planes.isVisible, series.isVisible else { return }
            if !Self.isPlaced(planes.frame, home.frame) { planes.setFrame(home.frame, display: true) }
            check()
            let front = NSApp.orderedWindows.filter { $0.isVisible && (Self.isReconstruction($0) || Self.place(of: $0) != nil) }.prefix(2)
            guard !front.contains(planes) || !front.contains(series) else { return }
            series.orderFront(nil)
            planes.makeKeyAndOrderFront(nil)
        }
        return true
    }

    func showsPlanes(of place: SeriesPlace) -> Bool {
        guard let planes = Self.planesShown.first(where: { Self.source(of: $0) == place }) else { return false }
        let area = planes.frame.width * planes.frame.height
        return !NSApp.orderedWindows.prefix { $0 !== planes }.contains { window in
            guard window.isVisible, !window.isMiniaturized, !Self.isReconstruction(window), Self.place(of: window) != nil else { return false }
            let part = window.frame.intersection(planes.frame)
            return part.width * part.height > area / 4
        }
    }

    func unpairPlanes() {
        stopSettling()
        for item in planesKept where item.window.isVisible && item.window.frame != item.frame { item.window.setFrame(item.frame, display: true) }
        planesKept = []
    }

    func closePlanes(of place: SeriesPlace) {
        let windows = Self.planesShown.filter { Self.source(of: $0) == place }
        // O IsiX mostra outra vez, logo em seguida, o MPR que acabou de abrir: fechado antes disso, ele voltaria à tela vazio e sem comandos.
        Task { @MainActor in
            for window in windows { window.close() }
        }
    }

    /// Os MPR que cobrem as séries do monitor deles, da frente para trás.
    private static var planesOverSeries: [NSWindow] {
        var open: [NSScreen] = [], planes: [NSWindow] = []
        for window in NSApp.orderedWindows where window.isVisible && !window.isMiniaturized {
            guard let screen = window.screen else { continue }
            if place(of: window) != nil { open.append(screen) } else if isReconstruction(window), !open.contains(screen) { planes.append(window) }
        }
        return planes
    }

    func behindPlanes(_ arrange: () -> Void) {
        let planes = Self.planesOverSeries, isLeading = isReconstructionInFront
        arrange()
        guard let first = planes.first else { return }
        let pending = settlement
        if isLeading { hold(first, among: shown.map(\.window) + planes.dropFirst()) }
        settle { [weak self] in
            pending?()
            let over = Self.planesOverSeries
            guard planes.contains(where: { $0.isVisible && !over.contains($0) }) || (isLeading && self?.isReconstructionInFront == false) else { return }
            for window in planes.reversed() where window.isVisible { window.orderFront(nil) }
            // Com as imagens em dois monitores, a série que se lia no outro continua sendo a da vez.
            if isLeading { first.makeKeyAndOrderFront(nil) } else { self?.leading?.orderFront(nil) }
        }
    }

    /// O MPR desta série e os três quadros dele, na ordem do IsiX.
    private static func planes(of place: SeriesPlace) -> (window: NSWindow, panes: [NSView])? {
        guard let window = planesShown.first(where: { source(of: $0) == place }), let controller = window.windowController else { return nil }
        let panes = (1...3).compactMap { number -> NSView? in
            let name = "mprView\(number)"
            return controller.responds(to: NSSelectorFromString(name)) ? controller.value(forKey: name) as? NSView : nil
        }
        return panes.count == 3 ? (window, panes) : nil
    }

    func screen(of place: SeriesPlace) -> PlanesOnScreen? {
        guard let (window, panes) = Self.planes(of: place) else { return nil }
        return PlanesOnScreen(window: [Double(window.frame.width), Double(window.frame.height)],
                              widths: panes.map { $0.isHiddenOrHasHiddenAncestor || $0.visibleRect.isEmpty ? 0 : Double($0.bounds.width) },
                              slab: Self.slab(of: window))
    }

    /// As chaves que os controles da janela do MPR usam.
    private static let slabMode = "clippingRangeMode", slabThickness = "clippingRangeThicknessInMm"

    private static func slab(of window: NSWindow) -> PlaneSlab? {
        guard let controller = window.windowController,
              ["clippingRangeMode", "setClippingRangeMode:", "getClippingRangeThicknessInMm", "setClippingRangeThicknessInMm:"]
                  .allSatisfy({ controller.responds(to: NSSelectorFromString($0)) }),
              let mode = controller.value(forKey: slabMode) as? NSNumber, let mm = controller.value(forKey: slabThickness) as? NSNumber else { return nil }
        return PlaneSlab(mode: mode.intValue, mm: (mm.doubleValue * 100).rounded() / 100)
    }

    /// O kit só move a cruz e inclina os planos. O resto é pedido como o usuário pediria: o gesto de dois dedos no trackpad, que vira e amplia
    /// a imagem de um plano; o duplo clique, que enche a janela com ele ou traz os três de volta; e os controles da espessura.
    func changePlanes(of place: SeriesPlace, _ change: PlanesChange) {
        guard let (window, panes) = Self.planes(of: place) else { return }
        switch change {
        case let .look(look):
            if look.degrees != 0 { panes[look.plane].rotate(with: PaneGesture(degrees: look.degrees)) }
            if look.zoom != 1 { panes[look.plane].magnify(with: PaneGesture(zoom: look.zoom)) }
        case let .fill(plane):
            // No canto do quadro, longe das marcas, que com uma ferramenta de medida na mão abririam a janela delas.
            let corner = panes[plane].convert(NSPoint(x: 3, y: 3), to: nil)
            func click(_ type: NSEvent.EventType) -> NSEvent? {
                NSEvent.mouseEvent(with: type, location: corner, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                   windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 2, pressure: 1)
            }
            guard let press = click(.leftMouseDown), let release = click(.leftMouseUp) else { return }
            panes[plane].mouseDown(with: press)
            panes[plane].mouseUp(with: release)
        case let .slab(slab):
            guard let controller = window.windowController, let now = Self.slab(of: window) else { return }
            if now.mode != slab.mode { controller.setValue(slab.mode, forKey: Self.slabMode) }
            if now.mm != slab.mm { controller.setValue(slab.mm, forKey: Self.slabThickness) }
        }
    }

    private static func isPlaced(_ now: NSRect, _ frame: NSRect) -> Bool {
        let isWide = abs(now.minX - frame.minX) < 5 && abs(now.maxX - frame.maxX) < 5
        return isWide && abs(now.minY - frame.minY) < 5 && abs(now.maxY - frame.maxY) < 5
    }

    /// O IsiX olha as teclas do último evento para mudar o que uma abertura faz: Option pede um intervalo de cortes, Control
    /// abre em 4D, Shift junta séries. Depois de um evento neutro, para ele nenhuma tecla está apertada.
    func releaseKeys() {
        guard let held = NSApp.currentEvent?.modifierFlags, !held.isDisjoint(with: [.option, .control, .shift, .command]),
              let neutral = NSEvent.otherEvent(with: .applicationDefined, location: .zero, modifierFlags: [],
                                               timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: 0, context: nil,
                                               subtype: 0, data1: 0, data2: 0) else { return }
        NSApp.postEvent(neutral, atStart: true)
        _ = NSApp.nextEvent(matching: .applicationDefined, until: nil, inMode: .default, dequeue: true)
    }

    func swap(_ place: SeriesPlace, to series: String) -> Bool {
        guard let window = shown.first(where: { $0.place == place })?.window else { return false }
        return load(series, into: window)
    }

    /// Abre outra série do mesmo exame nesta janela, como a miniatura do IsiX faz.
    @discardableResult
    private func load(_ uid: String, into window: NSWindow) -> Bool {
        releaseKeys()
        let selector = NSSelectorFromString("loadSeries:::keyImagesOnly:")
        guard let controller = window.windowController, let series = Self.series(uid, beside: controller),
              let browser = Self.browser, browser.responds(to: selector), let method = browser.method(for: selector) else { return false }
        typealias Load = @convention(c) (AnyObject, Selector, AnyObject?, AnyObject?, ObjCBool, ObjCBool) -> Unmanaged<AnyObject>?
        _ = unsafeBitCast(method, to: Load.self)(browser, selector, series, controller, true, false)
        return true
    }

    /// A lista de exames do IsiX.
    private static var browser: NSObject? {
        let current = NSSelectorFromString("currentBrowser")
        guard let kind = NSClassFromString("BrowserController") as? NSObject.Type, kind.responds(to: current) else { return nil }
        return kind.perform(current)?.takeUnretainedValue() as? NSObject
    }

    /// Outra série do exame que a janela mostra: pelo identificador dela ou, se o IsiX a partiu em várias, pelo da parte (`SeriesParts`).
    private static func series(_ id: String, beside controller: NSWindowController) -> NSObject? {
        guard controller.responds(to: seriesSelector), let shown = controller.perform(seriesSelector)?.takeUnretainedValue() as? NSObject,
              shown.responds(to: NSSelectorFromString("study")), let study = shown.value(forKey: "study") as? NSObject,
              study.responds(to: NSSelectorFromString("series")), let all = study.value(forKey: "series") as? Set<NSObject> else { return nil }
        return all.first { ($0 as? NSManagedObject)?.objectID.uriRepresentation().absoluteString == id }
            ?? all.first { text($0, "seriesDICOMUID") == id || text($0, "seriesInstanceUID") == id }
    }

    func captureSeriesKeys(_ handler: (@MainActor @Sendable (Int) -> Void)?) {
        if let seriesKeys { NSEvent.removeMonitor(seriesKeys) }
        seriesKeys = nil
        guard let handler else { return }
        seriesKeys = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let right: UInt16 = 124, left: UInt16 = 123
            guard event.keyCode == right || event.keyCode == left,
                  event.modifierFlags.intersection([.command, .shift, .option, .control]) == .command,
                  let window = NSApp.keyWindow, Self.place(of: window) != nil, !(window.firstResponder is NSText) else { return event }
            // Segurada, ela passaria por todas as séries.
            if !event.isARepeat { handler(event.keyCode == right ? 1 : -1) }
            return nil
        }
    }

    func captureReconstructionKeys(_ handler: (@MainActor @Sendable (KeyPress) -> Bool)?) {
        if let reconstructionKeys { NSEvent.removeMonitor(reconstructionKeys) }
        reconstructionKeys = nil
        guard let handler else { return }
        reconstructionKeys = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            guard let window = NSApp.keyWindow, Self.isReconstruction(window), !(window.firstResponder is NSText) else { return event }
            // No MPR 2D ortogonal, Y é do IsiX: a ferramenta que move a cruz.
            if event.characters?.lowercased() == Palette.planesKey, Self.isOrthogonal(window) { return event }
            let flags = event.modifierFlags
            let press = KeyPress(characters: event.characters, keyCode: event.keyCode, control: flags.contains(.control),
                                 option: flags.contains(.option), command: flags.contains(.command), shift: flags.contains(.shift))
            return handler(press) ? nil : event
        }
    }

    func captureGlobalKeys(_ handler: (@MainActor @Sendable (UInt16) -> Void)?) { globalKeys.handler = handler }

    var isAskingUser: Bool { NSApp.modalWindow != nil }

    func lockSeries() {
        guard let item = Self.menuItem("SyncSeries:") else { return }
        // O comando liga e desliga: com a trava já ligada, o primeiro desliga (ou trava só a janela nova) e o segundo liga
        // de novo, a partir dos cortes de agora.
        send("SyncSeries:")
        item.menu?.update()
        if item.state != .on { send("SyncSeries:") }
        // Travadas, as séries dos dois exames ficam na mesma escala em milímetros.
        let settings = NSSelectorFromString("propagateSettings")
        if let front = shown.first?.window.windowController, front.responds(to: settings) { front.perform(settings) }
    }

    /// O IsiX guarda em cada janela de imagem a distância com que ela segue as outras (`syncRelativeDiff`, em mm); a trava a calcula uma
    /// vez, ao ser ligada. Aqui ela passa a ser a destes dois cortes, com a posição de corte que o próprio IsiX usa.
    func keepTogether(_ place: SeriesPlace, at slice: Int, with other: SeriesPlace, at twin: Int) -> Bool {
        let windows = shown
        guard let mine = Self.lockedView(of: windows.first { $0.place == place }?.window),
              let its = Self.lockedView(of: windows.first { $0.place == other }?.window),
              let here = Self.location(of: slice, in: mine), let there = Self.location(of: twin, in: its),
              let base = (mine.value(forKey: Self.lockDistance) as? NSNumber)?.doubleValue else { return false }
        its.setValue(NSNumber(value: Float(base + there - here)), forKey: Self.lockDistance)
        return true
    }

    private static let lockDistance = "syncRelativeDiff"

    /// A imagem de uma janela do IsiX, se ela está travada com as de outros exames.
    private static func lockedView(of window: NSWindow?) -> NSObject? {
        let image = NSSelectorFromString("imageView")
        guard let controller = window?.windowController, controller.responds(to: image),
              let view = controller.perform(image)?.takeUnretainedValue() as? NSObject,
              ["syncSeriesIndex", "dcmPixList", lockDistance, "setSyncRelativeDiff:"].allSatisfy({ view.responds(to: NSSelectorFromString($0)) }),
              let index = (view.value(forKey: "syncSeriesIndex") as? NSNumber)?.intValue, index != -1 else { return nil }
        return view
    }

    private static func location(of slice: Int, in view: NSObject) -> Double? {
        guard let images = view.value(forKey: "dcmPixList") as? NSArray, (0..<images.count).contains(slice),
              let image = images[slice] as? NSObject, image.responds(to: NSSelectorFromString("sliceLocation")) else { return nil }
        return (image.value(forKey: "sliceLocation") as? NSNumber)?.doubleValue
    }

    func close(studies: Set<String>) {
        stopSettling()
        for study in studies {
            guard let first = shown.first(where: { $0.place.study == study })?.window else { continue }
            if let item = Self.menuItem("closeViewersOfThisStudy:") {
                // O comando do IsiX: vale para a janela da frente, fecha também os 3D e pergunta se há marca que se perderia.
                first.makeKeyAndOrderFront(nil)
                NSApp.sendAction(item.action!, to: item.target, from: nil)
            } else {
                for item in shown where item.place.study == study { item.window.close() }
            }
        }
        // As minimizadas no Dock não estão entre as da tela, e para o IsiX continuam abertas.
        for window in NSApp.windows where window.isMiniaturized {
            if let place = Self.place(of: window), studies.contains(place.study) { window.close() }
        }
        studies.forEach(closeLostPlanes)
    }

    func closeLostPlanes(of study: String?) {
        for window in NSApp.windows where (window.isVisible || window.isMiniaturized) && Self.isLost(window) {
            guard study.map({ Self.exam(of: window) == $0 }) ?? (!window.isMiniaturized && Self.isBehindSeries(window)) else { continue }
            PluginLog.note("MPR sem série fechado")
            window.close()
        }
    }

    /// A janela de que este MPR saiu mostra outra série. Só acontece com o MPR 3D: com os outros abertos, o IsiX não troca a série.
    private static func isLost(_ window: NSWindow) -> Bool {
        let viewer = "viewer2D"
        guard isReconstruction(window), let controller = window.windowController, controller.responds(to: NSSelectorFromString(viewer)) else { return false }
        return controller.value(forKey: viewer) == nil
    }

    /// O exame de um MPR que perdeu a série, dito pelas imagens dele.
    private static func exam(of window: NSWindow) -> String? {
        let images = "pixList", study = "studyObj"
        guard let controller = window.windowController, controller.responds(to: NSSelectorFromString(images)),
              let image = (controller.value(forKey: images) as? NSArray)?.firstObject as? NSObject, image.responds(to: NSSelectorFromString(study)) else { return nil }
        return (image.value(forKey: study) as? NSObject).flatMap { text($0, "studyInstanceUID") }
    }

    /// As séries cobrem mais da metade desta janela?
    private static func isBehindSeries(_ window: NSWindow) -> Bool {
        let above = NSApp.orderedWindows.prefix { $0 !== window }.filter { $0.isVisible && !$0.isMiniaturized && place(of: $0) != nil }
        return ScreenWindow.hidden(window.frame, behind: above.map { ScreenWindow(number: $0.windowNumber, isOurs: false, frame: $0.frame) }) > 0.5
    }

    func close(_ place: SeriesPlace) {
        for item in shown where item.place == place { item.window.close() }
    }

    func nextInList(after study: String, where isWaiting: (String) -> Bool) -> String? {
        guard let list = Self.examList else { return nil }
        for row in ListOrder.rows(after: Self.row(of: study, in: list), count: list.numberOfRows) {
            if let next = Self.study(at: row, of: list), next != study, isWaiting(next) { return next }
        }
        return nil
    }

    func returnToPreviousApp(next: String?) {
        let order = windowsInSight, covered = (report ?? reportScreen(order)).covered
        if shown.isEmpty {
            // A lista de exames fica aberta no IsiX, com o foco e com o próximo exame marcado. O IsiX deixa o foco na miniatura da
            // última série, e ali Enter abriria de novo o exame que acabou de ser concluído.
            // Atrás do laudo em tela cheia, ela não vem: o macOS trocaria a tela cheia por ela e, logo depois, de volta.
            let isHidden = Self.openList.map { list in !order.contains { $0.number == list.windowNumber } } ?? false
            if !isHidden || previousApp?.isTerminated != false { send("showDatabase:") }
            let focus = NSSelectorFromString("selectDatabaseOutline")
            if let browser = Self.browser, browser.responds(to: focus) { browser.perform(focus) }
            if let next, let list = Self.examList, let row = Self.row(of: next, in: list) {
                list.selectRowIndexes(IndexSet(integer: row), byExtendingSelection: false)
                list.scrollRowToVisible(row)
            }
        }
        guard let app = previousApp, !app.isTerminated else { return }
        NSApp.yieldActivation(to: app)
        app.activate(from: .current, options: [])
        // O macOS só traz a janela do laudo: a página do PACS, ao lado dele, ficaria embaixo da lista.
        returnedAt = ProcessInfo.processInfo.systemUptime
        uncover(covered)
    }

    // MARK: lista de exames

    /// A lista de exames do IsiX, com a ordem, o álbum e a busca que estão na tela.
    private static var examList: NSOutlineView? {
        guard let browser, browser.responds(to: NSSelectorFromString("databaseOutline")) else { return nil }
        return browser.value(forKey: "databaseOutline") as? NSOutlineView
    }

    private static func study(at row: Int, of list: NSOutlineView) -> String? {
        (list.item(atRow: row) as? NSObject).flatMap { text($0, "studyInstanceUID") }
    }

    /// A linha de um exame; em geral, a que está marcada.
    private static func row(of study: String, in list: NSOutlineView) -> Int? {
        let marked = list.selectedRow
        if marked >= 0, self.study(at: marked, of: list) == study { return marked }
        return (0..<list.numberOfRows).first { self.study(at: $0, of: list) == study }
    }

    func keysTakenByIsiX() -> Set<String> {
        var keys = UserDefaults.standard.dictionary(forKey: "HOTKEYS") ?? [:]
        // De fábrica, Y escolhe a cruz do MPR 2D ortogonal, que sobre uma série e no MPR 3D não faz nada.
        let crossOfOrthogonal = 40
        if (keys[Palette.planesKey] as? NSNumber)?.intValue == crossOfOrthogonal { keys[Palette.planesKey] = nil }
        return Set(keys.keys.map { $0.lowercased() })
    }
}

/// A conta do IsiX que leva de um ponto da vista ao pixel da imagem, com o zoom, o giro e os espelhamentos dela.
@objc private protocol ImagePixels {
    @objc(ConvertFromNSView2GL:) func pixel(at point: NSPoint) -> NSPoint
}

/// Um gesto de dois dedos no trackpad, no fim: gira (em graus, no sentido anti-horário) ou amplia.
private final class PaneGesture: NSEvent {
    private let degrees: Float
    private let growth: CGFloat

    init(degrees: Double = 0, zoom: Double = 1) {
        self.degrees = Float(degrees)
        growth = CGFloat(zoom - 1)
        super.init()
    }

    required init?(coder: NSCoder) { nil }

    override var rotation: Float { degrees }
    override var magnification: CGFloat { growth }
    override var phase: NSEvent.Phase { .ended }
}
#endif
