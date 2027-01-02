//  NeuroLaudo — os avisos sobre a imagem: não pedem clique, não tiram o foco e somem sozinhos. Só compila em macOS.

#if canImport(AppKit)
import AppKit

/// Uma janelinha escura, sem borda, que ignora o mouse.
@MainActor class OverlayPanel {
    let panel: NSPanel
    let stack = NSStackView()
    private var hiding: Task<Void, Never>?

    init() {
        panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 300, height: 80), styleMask: [.borderless, .nonactivatingPanel],
                        backing: .buffered, defer: true)
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.ignoresMouseEvents = true
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.animationBehavior = .none
        panel.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary, .ignoresCycle]
        // Escuro sempre: a sala de laudo é escura.
        panel.appearance = NSAppearance(named: .darkAqua)
        let back = NSVisualEffectView()
        back.material = .hudWindow
        back.state = .active
        back.blendingMode = .behindWindow
        back.wantsLayer = true
        back.layer?.cornerRadius = 12
        back.layer?.masksToBounds = true
        stack.translatesAutoresizingMaskIntoConstraints = false
        back.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: back.leadingAnchor), stack.trailingAnchor.constraint(equalTo: back.trailingAnchor),
            stack.topAnchor.constraint(equalTo: back.topAnchor), stack.bottomAnchor.constraint(equalTo: back.bottomAnchor),
        ])
        stack.edgeInsets = NSEdgeInsets(top: 12, left: 18, bottom: 12, right: 18)
        panel.contentView = back
    }

    /// Mostra embaixo, no meio da tela da janela `window` ou, com o laudo na frente, da tela das imagens, por `seconds`; `nil`: até `hide`.
    func present(near window: NSWindow?, for seconds: TimeInterval?) {
        hiding?.cancel()
        stack.layoutSubtreeIfNeeded()
        // O NSStackView vertical não conta a margem direita na largura: soma as margens ao maior dos filhos.
        let widest = stack.arrangedSubviews.map(\.fittingSize.width).max() ?? 0
        let size = NSSize(width: max(stack.fittingSize.width, widest + stack.edgeInsets.left + stack.edgeInsets.right).rounded(.up),
                          height: stack.fittingSize.height)
        let screen = (NSApp.isActive ? window?.screen ?? NSApp.mainWindow?.screen : nil) ?? AppKitDesk.noticeScreen
        let area = screen?.visibleFrame ?? .zero
        panel.setFrame(NSRect(x: (area.midX - size.width / 2).rounded(), y: area.minY + 56, width: size.width, height: size.height), display: true)
        panel.alphaValue = 1
        panel.orderFrontRegardless()
        guard let seconds else { return }
        hiding = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            guard !Task.isCancelled else { return }
            await NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.35
                self?.panel.animator().alphaValue = 0
            }
            guard !Task.isCancelled else { return }
            self?.panel.orderOut(nil)
        }
    }

    func hide() {
        hiding?.cancel()
        panel.orderOut(nil)
    }

    static func label(_ text: String, size: CGFloat, weight: NSFont.Weight = .regular, color: NSColor = .labelColor,
                      width: CGFloat? = nil) -> NSTextField {
        let label = width == nil ? NSTextField(labelWithString: text) : NSTextField(wrappingLabelWithString: text)
        label.font = .systemFont(ofSize: size, weight: weight)
        label.textColor = color
        label.isSelectable = false
        if let width { label.preferredMaxLayoutWidth = width }
        return label
    }

    /// Uma tecla desenhada.
    static func keyCap(_ letter: String) -> NSView {
        let text = label(letter.uppercased(), size: 12, weight: .semibold)
        text.alignment = .center
        text.translatesAutoresizingMaskIntoConstraints = false
        let cap = NSView()
        cap.wantsLayer = true
        cap.layer?.cornerRadius = 4
        cap.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.16).cgColor
        cap.addSubview(text)
        NSLayoutConstraint.activate([
            cap.widthAnchor.constraint(equalToConstant: 22), cap.heightAnchor.constraint(equalToConstant: 20),
            text.centerXAnchor.constraint(equalTo: cap.centerXAnchor), text.centerYAnchor.constraint(equalTo: cap.centerYAnchor),
        ])
        return cap
    }
}

/// O resultado de um comando.
@MainActor final class NoticeHUD: OverlayPanel {
    static let width: CGFloat = 620

    func show(_ outcome: MeasureOutcome, near window: NSWindow?) {
        let isProblem = outcome.style == .problem
        var rows: [NSView] = [Self.label(outcome.title, size: 13, weight: .semibold, color: isProblem ? .systemOrange : .secondaryLabelColor)]
        rows.append(Self.label(outcome.text, size: 15, width: Self.width))
        if let copied = outcome.copied {
            // O que foi copiado, se não é o que já está escrito acima.
            let isWritten = outcome.text.contains(copied)
            rows.append(Self.label(isWritten ? "✓ Copiado" : "✓ Copiado: " + copied, size: 13, weight: .medium, color: .systemGreen, width: Self.width))
        }
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 5
        stack.setViews(rows, in: .leading)
        // Tempo de ler: uma frase curta some logo; um texto longo fica mais.
        let reading = 3 + Double(outcome.text.count) / 22
        present(near: window, for: outcome.stays ? nil : min(max(reading, isProblem ? 7 : 5), 16))
    }
}

/// As letras dos comandos, enquanto a próxima tecla é esperada.
@MainActor final class KeysHUD: OverlayPanel {
    override init() {
        super.init()
        // Três colunas.
        let rows = (Palette.actions.count + 2) / 3
        var columns: [NSView] = []
        for start in stride(from: 0, to: Palette.actions.count, by: rows) {
            let views = Palette.actions[start..<min(start + rows, Palette.actions.count)].map { action -> NSView in
                let row = NSStackView(views: [Self.keyCap(action.key), Self.label(action.title, size: 13)])
                row.spacing = 8
                return row
            }
            let column = NSStackView(views: views)
            column.orientation = .vertical
            column.alignment = .leading
            column.spacing = 6
            columns.append(column)
        }
        let grid = NSStackView(views: columns)
        grid.alignment = .top
        grid.spacing = 26
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 10
        stack.setViews([Self.label("NeuroLaudo: aperte a letra. N de novo abre o painel.", size: 12, weight: .medium, color: .secondaryLabelColor),
                        grid], in: .leading)
    }
}
#endif
