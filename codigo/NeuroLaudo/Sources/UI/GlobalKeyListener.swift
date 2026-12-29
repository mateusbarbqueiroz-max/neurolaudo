//  NeuroLaudo — recebe do macOS as teclas ⌃⌥ enquanto outro programa está na frente. Não lê o que se digita: o macOS entrega só as
//  combinações registradas, e por isso não pede permissão. Só compila em macOS.

#if canImport(AppKit)
import AppKit
import Carbon.HIToolbox

@MainActor final class GlobalKeyListener: NSObject {
    /// Quem recebe o código da tecla; sem ninguém, as teclas são dos outros programas.
    var handler: (@MainActor @Sendable (UInt16) -> Void)? {
        didSet { update() }
    }

    fileprivate static weak var current: GlobalKeyListener?
    fileprivate static let signature: OSType = 0x4E4C_4155 // «NLAU»
    private var registered: [EventHotKeyRef] = []
    private var isListening = false

    override init() {
        super.init()
        Self.current = self
        for name in [NSApplication.didBecomeActiveNotification, NSApplication.didResignActiveNotification] {
            NotificationCenter.default.addObserver(self, selector: #selector(activationChanged(_:)), name: name, object: nil)
        }
    }

    @objc private func activationChanged(_ note: Notification) { update(isActive: note.name == NSApplication.didBecomeActiveNotification) }

    /// Com o IsiX na frente, ⌃⌥ e a letra são os atalhos de menu dele.
    private func update(isActive: Bool = NSApp.isActive) {
        registered.forEach { UnregisterEventHotKey($0) }
        registered = []
        guard handler != nil, !isActive else { return }
        if !isListening {
            var kind = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
            isListening = InstallEventHandler(GetEventDispatcherTarget(), globalKeyPressed, 1, &kind, nil, nil) == noErr
        }
        for code in GlobalKeys.commands.keys {
            var key: EventHotKeyRef?
            let id = EventHotKeyID(signature: Self.signature, id: UInt32(code))
            // Uma combinação que já é de outro programa é recusada: as demais continuam valendo.
            if RegisterEventHotKey(UInt32(code), UInt32(controlKey | optionKey), id, GetEventDispatcherTarget(), 0, &key) == noErr, let key {
                registered.append(key)
            }
        }
    }
}

private func globalKeyPressed(_ call: EventHandlerCallRef?, _ event: EventRef?, _ data: UnsafeMutableRawPointer?) -> OSStatus {
    var id = EventHotKeyID()
    let status = GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                                   MemoryLayout<EventHotKeyID>.size, nil, &id)
    let code = UInt16(truncatingIfNeeded: id.id), signature = id.signature
    return MainActor.assumeIsolated {
        guard status == noErr, signature == GlobalKeyListener.signature, let handler = GlobalKeyListener.current?.handler else {
            return OSStatus(eventNotHandledErr)
        }
        // Com uma pergunta do IsiX à espera de resposta, a tecla não faz nada, como um atalho de menu.
        guard NSApp.modalWindow == nil else { return noErr }
        handler(code)
        return noErr
    }
}
#endif
