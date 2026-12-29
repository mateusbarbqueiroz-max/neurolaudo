//  NeuroLaudo — as janelas do IsiX: lado a lado, par com o exame anterior, trava das séries e fechamento.
//  Só compila em macOS.
//
//  O kit não dá acesso às janelas. O complemento roda dentro do IsiX, então usa os mesmos comandos de menu que o
//  usuário usaria; se um deles mudar de nome em outra versão, o comando deixa de agir, sem derrubar nada.

#if canImport(AppKit)
import AppKit

@MainActor final class AppKitDesk: NSObject, DeskManaging {
    /// Uma janela de imagens e a série que ela mostra.
    private struct Shown {
        var window: NSWindow
        var place: SeriesPlace
    }

    private var previousApp: NSRunningApplication?
    /// Refaz o par depois que o IsiX termina de arrumar as janelas por conta própria.
    private var pairTask: Task<Void, Never>?

    override init() {
        super.init()
        if let front = NSWorkspace.shared.frontmostApplication { remember(front) }
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(appActivated(_:)),
                                                          name: NSWorkspace.didActivateApplicationNotification, object: nil)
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

    func window(number: Int) -> NSWindow? { NSApp.window(withWindowNumber: number) }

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

    func tile() {
        pairTask?.cancel()
        let windows = shown
        guard let first = windows.first else { return }
        // Da última para a primeira: a que estava na frente continua na frente, agora por cima da lista de exames.
        for item in windows.reversed() { item.window.orderFront(nil) }
        first.window.makeKeyAndOrderFront(nil)
        send("tileWindows:")
    }

    func pair(_ current: SeriesPlace, with prior: SeriesPlace) -> Bool {
        tile()
        let windows = shown
        guard let left = windows.first(where: { $0.place == current })?.window,
              let right = windows.first(where: { $0.place == prior })?.window, left !== right else { return false }
        // A área das imagens: a que o IsiX acabou de usar na tela da série atual.
        let area = windows.map(\.window).filter { $0.screen === left.screen }.map(\.frame).reduce(left.frame) { $0.union($1) }
        arrange(left, right, in: area)
        // O IsiX pode arrumar as janelas de novo logo depois de abrir uma.
        pairTask = Task { @MainActor [weak self, weak left, weak right] in
            for _ in 0..<4 {
                try? await Task.sleep(nanoseconds: 300_000_000)
                guard !Task.isCancelled, let left, let right, left.isVisible, right.isVisible else { return }
                if left.frame.width > area.width * 0.55 || left.frame.width < area.width * 0.45 || right.frame.minX < area.midX - 5 {
                    self?.arrange(left, right, in: area)
                }
            }
        }
        return true
    }

    private func arrange(_ left: NSWindow, _ right: NSWindow, in area: NSRect) {
        let half = NSRect(x: area.minX, y: area.minY, width: (area.width / 2).rounded(), height: area.height)
        right.setFrame(half.offsetBy(dx: half.width, dy: 0), display: true)
        left.setFrame(half, display: true)
        right.orderFront(nil)
        left.makeKeyAndOrderFront(nil)
    }

    func lockSeries() {
        guard let item = Self.menuItem("SyncSeries:") else { return }
        // O comando liga e desliga: com a trava já ligada, o primeiro desliga (ou trava só a janela nova) e o segundo liga
        // de novo, a partir dos cortes de agora.
        send("SyncSeries:")
        item.menu?.update()
        if item.state != .on { send("SyncSeries:") }
    }

    func close(studies: Set<String>) {
        pairTask?.cancel()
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
    }

    func returnToPreviousApp() {
        // A lista de exames fica aberta no IsiX, para o próximo.
        if shown.isEmpty { send("showDatabase:") }
        guard let app = previousApp, !app.isTerminated else { return }
        NSApp.yieldActivation(to: app)
        app.activate(from: .current, options: [])
    }

    func keysTakenByIsiX() -> Set<String> {
        Set((UserDefaults.standard.dictionary(forKey: "HOTKEYS") ?? [:]).keys.map { $0.lowercased() })
    }
}
#endif
