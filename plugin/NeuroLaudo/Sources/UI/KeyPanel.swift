//  NeuroLaudo — painel flutuante que lê as teclas antes dos botões. Só compila em macOS.

#if canImport(AppKit)
import AppKit

final class KeyPanel: NSPanel {
    /// Devolve verdadeiro se usou a tecla.
    var onKey: ((_ letter: String, _ code: UInt16) -> Bool)?
    private var keeper: PanelKeeper?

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

    /// Do tamanho do conteúdo e onde o usuário o deixou; antes disso, embaixo à direita, para não cobrir a imagem que se está avaliando.
    func settle(name: String) {
        contentView?.layoutSubtreeIfNeeded()
        setContentSize(contentView?.fittingSize ?? frame.size)
        keeper = PanelKeeper(self, name: name) { area, size in NSPoint(x: area.maxX - size.width - 20, y: area.minY + size.height + 20) }
    }

    override func makeKeyAndOrderFront(_ sender: Any?) {
        keeper?.place()
        super.makeKeyAndOrderFront(sender)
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
