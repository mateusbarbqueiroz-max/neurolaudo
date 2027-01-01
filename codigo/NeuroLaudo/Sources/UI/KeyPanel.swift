//  NeuroLaudo — painel flutuante que lê as teclas antes dos botões. Só compila em macOS.

#if canImport(AppKit)
import AppKit

final class KeyPanel: NSPanel {
    /// Devolve verdadeiro se usou a tecla.
    var onKey: ((_ letter: String, _ code: UInt16) -> Bool)?

    init(title: String, size: NSSize) {
        // `nonactivatingPanel`: chamado com o programa do laudo na frente, recebe as teclas e, ao fechar, elas voltam para o laudo.
        super.init(contentRect: NSRect(origin: .zero, size: size), styleMask: [.titled, .closable, .utilityWindow, .nonactivatingPanel],
                   backing: .buffered, defer: true)
        self.title = title
        isFloatingPanel = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        // A sala de laudo é escura.
        appearance = NSAppearance(named: .darkAqua)
    }

    /// Do tamanho do conteúdo e, na primeira vez, embaixo à direita, para não cobrir a imagem que se está avaliando. Depois,
    /// onde o usuário deixou.
    func settle(name: String) {
        contentView?.layoutSubtreeIfNeeded()
        let size = contentView?.fittingSize ?? frame.size
        setContentSize(size)
        if let area = AppKitDesk.noticeScreen?.visibleFrame { setFrameOrigin(NSPoint(x: area.maxX - frame.width - 20, y: area.minY + 20)) }
        setFrameAutosaveName(name)
        // A posição guardada traz também o tamanho de antes.
        let top = NSPoint(x: frame.minX, y: frame.maxY)
        setContentSize(size)
        setFrameTopLeftPoint(top)
    }

    override var canBecomeKey: Bool { true }

    override func sendEvent(_ event: NSEvent) {
        // Uma nota segurada valeria também para os campos seguintes; as setas e a tecla de apagar podem se repetir.
        if event.type == .keyDown, event.isARepeat, event.specialKey == nil { return }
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
