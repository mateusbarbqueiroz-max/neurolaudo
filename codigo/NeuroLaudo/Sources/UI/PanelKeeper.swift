//  NeuroLaudo — guarda e devolve o lugar de cada painel.

#if canImport(AppKit)
import AppKit

/// Põe o painel no lugar cada vez que ele abre, e guarda aquele para onde o usuário o arrastou (`PanelPlace`).
@MainActor final class PanelKeeper: NSObject {
    private static let savedKey = "NeuroLaudoLugares"

    private weak var panel: NSPanel?
    private let name: String
    /// O canto de cima, à esquerda, de um painel que nunca foi arrastado, na área útil do monitor das imagens.
    private let home: @MainActor (_ area: NSRect, _ size: NSSize) -> NSPoint
    private var saving: Task<Void, Never>?

    init(_ panel: NSPanel, name: String, home: @escaping @MainActor (_ area: NSRect, _ size: NSSize) -> NSPoint) {
        self.panel = panel
        self.name = name
        self.home = home
        super.init()
        NotificationCenter.default.addObserver(self, selector: #selector(moved(_:)), name: NSWindow.didMoveNotification, object: panel)
    }

    /// Antes de o painel aparecer, já do tamanho certo.
    func place() {
        guard let panel, !panel.isVisible else { return }
        let size = panel.frame.size, saved = UserDefaults.standard.dictionary(forKey: Self.savedKey)?[key] as? [Double]
        let top = PanelPlace.top(saved: saved, size: size, areas: NSScreen.screens.map(\.visibleFrame))
            ?? AppKitDesk.noticeScreen.map { home($0.visibleFrame, size) }
        if let top { panel.setFrameTopLeftPoint(top) }
    }

    private var key: String { PanelPlace.key(name, screens: NSScreen.screens.map(\.frame)) }

    /// O macOS avisa a cada passo do arrasto, e também quando é o próprio complemento que muda o painel de lugar ou de altura.
    @objc private func moved(_ note: Notification) {
        guard NSEvent.pressedMouseButtons & 1 != 0, panel?.isVisible == true else { return }
        saving?.cancel()
        saving = Task { @MainActor [weak self] in
            repeat { try? await Task.sleep(nanoseconds: 200_000_000) } while !Task.isCancelled && NSEvent.pressedMouseButtons != 0
            guard !Task.isCancelled, let self, let panel = self.panel else { return }
            var all = UserDefaults.standard.dictionary(forKey: Self.savedKey) ?? [:]
            all[self.key] = [Double(panel.frame.minX), Double(panel.frame.maxY)]
            UserDefaults.standard.set(all, forKey: Self.savedKey)
        }
    }
}
#endif
