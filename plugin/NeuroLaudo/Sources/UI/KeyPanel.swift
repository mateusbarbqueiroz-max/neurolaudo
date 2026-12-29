//  NeuroLaudo — painel flutuante que lê as teclas antes dos botões. Só compila em macOS.

#if canImport(AppKit)
import AppKit

final class KeyPanel: NSPanel {
    /// Devolve verdadeiro se usou a tecla.
    var onKey: ((_ letter: String, _ code: UInt16) -> Bool)?

    init(title: String, size: NSSize) {
        super.init(contentRect: NSRect(origin: .zero, size: size), styleMask: [.titled, .closable, .utilityWindow], backing: .buffered, defer: true)
        self.title = title
        isFloatingPanel = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
    }

    override var canBecomeKey: Bool { true }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, event.modifierFlags.isDisjoint(with: [.command, .control, .option]),
           onKey?((event.charactersIgnoringModifiers ?? "").lowercased(), event.keyCode) == true { return }
        super.sendEvent(event)
    }

    enum Code {
        static let escape: UInt16 = 53
        static let enter: Set<UInt16> = [36, 76]
        static let up: UInt16 = 126
        static let down: UInt16 = 125
        static let tab: UInt16 = 48
        static let delete: UInt16 = 51
    }
}
#endif
