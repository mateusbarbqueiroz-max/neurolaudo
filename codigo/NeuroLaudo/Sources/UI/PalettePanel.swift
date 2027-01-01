//  NeuroLaudo — o painel fixo: o exame da frente, os comandos e as frases prontas (um clique copia). Fica por cima dos
//  outros programas e não tira o foco deles, para colar no laudo com ⌘V logo depois do clique. Só compila em macOS.
//  Os comandos vêm antes de tudo que muda de tamanho: cada botão fica sempre no mesmo lugar, exame após exame.

#if canImport(AppKit)
import AppKit

/// Botão que aceita o primeiro clique mesmo com o painel sem foco e guarda o que fazer.
@MainActor final class PanelButton: NSButton {
    private var run: (@MainActor () -> Void)?

    convenience init(_ title: String, tip: String? = nil, run: @escaping @MainActor () -> Void) {
        self.init(title: title, target: nil, action: nil)
        self.run = run
        target = self
        action = #selector(pressed(_:))
        toolTip = tip
        controlSize = .small
        font = .systemFont(ofSize: NSFont.systemFontSize(for: .small))
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    @objc private func pressed(_ sender: Any?) { run?() }
}

@MainActor final class PalettePanel: NSObject, NSWindowDelegate {
    private static let width: CGFloat = 316

    private let panel: NSPanel
    private let stack = NSStackView()
    private var actions: PanelActions?
    private var state = PanelState()
    /// A linha recém-copiada, para mostrar a confirmação nela.
    private var copiedLine: String?
    private var copiedReset: Task<Void, Never>?

    var isVisible: Bool { panel.isVisible }
    var frame: CGRect { panel.frame }
    /// A última posição em que as imagens foram arrumadas ao lado dele.
    private var side: CGFloat?
    private var moving: Task<Void, Never>?

    override init() {
        panel = NSPanel(contentRect: NSRect(x: 40, y: 200, width: Self.width, height: 500),
                        styleMask: [.titled, .closable, .utilityWindow, .nonactivatingPanel], backing: .buffered, defer: true)
        super.init()
        panel.title = "NeuroLaudo"
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.appearance = NSAppearance(named: .darkAqua)
        panel.delegate = self
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 7
        stack.edgeInsets = NSEdgeInsets(top: 12, left: 14, bottom: 12, right: 14)
        panel.contentView = stack
        if let area = AppKitDesk.noticeScreen?.visibleFrame {
            panel.setFrameTopLeftPoint(NSPoint(x: area.maxX - Self.width - 16, y: area.maxY - 60))
        }
        panel.setFrameAutosaveName("NeuroLaudoPainel")
        NotificationCenter.default.addObserver(self, selector: #selector(windowChanged(_:)), name: NSWindow.didBecomeMainNotification, object: nil)
    }

    @objc private func windowChanged(_ note: Notification) { if panel.isVisible { actions?.refresh() } }

    func windowWillClose(_ notification: Notification) { actions?.closed() }

    /// O macOS avisa a cada passo do arrasto; só o lugar em que o usuário soltou o painel conta. Mudar de altura não importa.
    func windowDidMove(_ notification: Notification) {
        guard panel.isVisible, panel.frame.minX != side else { return }
        moving?.cancel()
        moving = Task { @MainActor [weak self] in
            repeat { try? await Task.sleep(nanoseconds: 300_000_000) } while !Task.isCancelled && NSEvent.pressedMouseButtons != 0
            guard !Task.isCancelled, let self, self.panel.isVisible else { return }
            self.side = self.panel.frame.minX
            self.actions?.moved()
        }
    }

    func show(_ state: PanelState, actions: PanelActions) {
        self.actions = actions
        update(state)
        side = panel.frame.minX
        panel.orderFrontRegardless()
    }

    func hide() { panel.orderOut(nil) }

    func update(_ state: PanelState) {
        self.state = state
        rebuild()
    }

    // MARK: conteúdo

    private var inner: CGFloat { Self.width - 28 }

    private func text(_ string: String, size: CGFloat = 12, weight: NSFont.Weight = .regular, color: NSColor = .labelColor) -> NSTextField {
        OverlayPanel.label(string, size: size, weight: weight, color: color, width: inner)
    }

    /// Texto de uma linha só, para o que vem abaixo não mudar de lugar com um nome comprido.
    private func header(_ string: String, size: CGFloat = 12, weight: NSFont.Weight = .regular, color: NSColor) -> NSTextField {
        let label = OverlayPanel.label(string, size: size, weight: weight, color: color)
        label.lineBreakMode = .byTruncatingTail
        label.toolTip = string
        label.translatesAutoresizingMaskIntoConstraints = false
        label.widthAnchor.constraint(equalToConstant: inner).isActive = true
        return label
    }

    private func title(_ string: String) -> NSTextField { text(string, size: 11, weight: .semibold, color: .secondaryLabelColor) }

    /// Botão de um comando, com a letra dele na frente: o painel também ensina as teclas.
    private func action(_ id: String, width: CGFloat) -> PanelButton? {
        guard let item = Palette.action(id: id) else { return nil }
        let key = item.key.uppercased(), name = item.short ?? item.title
        let button = PanelButton(name, tip: "\(item.title). Tecla: N e depois \(key), ou ⌃⌥\(key)" + (item.isDirect ? ", ou só \(key) sobre a imagem." : ".")) {
            [weak self] in self?.actions?.run(id)
        }
        let text = NSMutableAttributedString(string: key, attributes: [.font: NSFont.monospacedSystemFont(ofSize: 11, weight: .bold),
                                                                      .foregroundColor: NSColor.systemYellow])
        text.append(NSAttributedString(string: "  " + name, attributes: [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: NSColor.labelColor]))
        button.attributedTitle = text
        button.alignment = .left
        button.lineBreakMode = .byTruncatingTail
        button.translatesAutoresizingMaskIntoConstraints = false
        button.widthAnchor.constraint(equalToConstant: width).isActive = true
        return button
    }

    /// Comandos em duas colunas iguais.
    private func pairs(_ ids: [String]) -> [NSView] {
        let buttons = ids.compactMap { action($0, width: (inner - 6) / 2) }
        return stride(from: 0, to: buttons.count, by: 2).map { row(Array(buttons[$0..<min($0 + 2, buttons.count)])) }
    }

    private func row(_ views: [NSView]) -> NSStackView {
        let row = NSStackView(views: views)
        row.spacing = 6
        return row
    }

    private func separator() -> NSView {
        let line = NSBox()
        line.boxType = .separator
        line.translatesAutoresizingMaskIntoConstraints = false
        line.widthAnchor.constraint(equalToConstant: inner).isActive = true
        return line
    }

    private func sentence(_ line: PanelLine) -> NSView {
        let head = title(copiedLine == line.id ? line.label + "  ✓ copiado" : line.label)
        if copiedLine == line.id { head.textColor = .systemGreen }
        let button = PanelButton(line.text, tip: "Clique para copiar") { [weak self] in self?.copy(line.id) }
        button.isBordered = false
        button.alignment = .left
        button.contentTintColor = .labelColor
        button.cell?.wraps = true
        button.cell?.lineBreakMode = .byWordWrapping
        button.font = .systemFont(ofSize: 12)
        button.translatesAutoresizingMaskIntoConstraints = false
        let textWidth = inner - (line.isRemovable ? 26 : 0)
        button.widthAnchor.constraint(equalToConstant: textWidth).isActive = true
        let height = button.cell?.cellSize(forBounds: NSRect(x: 0, y: 0, width: textWidth, height: 1000)).height ?? 18
        button.heightAnchor.constraint(equalToConstant: height).isActive = true
        var parts: [NSView] = [button]
        if line.isRemovable {
            let remove = PanelButton("✕", tip: "Tirar esta frase do texto") { [weak self] in self?.actions?.removeLine(line.id) }
            remove.isBordered = false
            parts.append(remove)
        }
        let body = row(parts)
        body.alignment = .top
        let column = NSStackView(views: [head, body] + (line.warning.map { [text("⚠︎ " + $0, size: 11, color: .systemOrange)] } ?? []))
        column.orientation = .vertical
        column.alignment = .leading
        column.spacing = 1
        return column
    }

    private func copy(_ id: String) {
        actions?.copyLine(id)
        copiedLine = id
        rebuild()
        copiedReset?.cancel()
        copiedReset = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 1_800_000_000)
            guard !Task.isCancelled else { return }
            self?.copiedLine = nil
            self?.rebuild()
        }
    }

    @objc private func clinicChanged(_ sender: NSSegmentedControl) { actions?.run(NeuroLaudoPlugin.Command.clinicToggle) }

    @objc private func optionChanged(_ sender: NSButton) {
        guard state.options.indices.contains(sender.tag) else { return }
        actions?.toggle(state.options[sender.tag].id)
    }

    private func rebuild() {
        let hasExam = !state.exam.isEmpty || !state.patient.isEmpty
        let name = hasExam ? (state.patient.isEmpty ? "Paciente sem nome" : state.patient) : "Nenhum exame na frente"
        var views: [NSView] = [header(name, size: 14, weight: .semibold, color: state.otherPatients > 0 ? .systemRed : .labelColor),
                               header(state.exam.isEmpty ? " " : state.exam, color: .secondaryLabelColor), separator()]
        let first = [NeuroLaudoPlugin.Command.technique, NeuroLaudoPlugin.Command.reportText]
        let elsewhere = first + [NeuroLaudoPlugin.Command.closeOthers, NeuroLaudoPlugin.Command.clinicToggle]
        views += pairs(first + Palette.actions.map(\.id).filter { !elsewhere.contains($0) })
        views.append(separator())

        if state.otherPatients > 0 {
            views.append(text(state.otherPatients == 1 ? "Há outro paciente na tela." : "Há \(state.otherPatients) outros pacientes na tela.",
                              weight: .semibold, color: .systemRed))
            if let button = action(NeuroLaudoPlugin.Command.closeOthers, width: inner) { views.append(button) }
        }
        if !state.unopened.isEmpty {
            let names = state.unopened.prefix(4).map { $0.isEmpty ? "sem nome" : $0 }.joined(separator: "; ")
            let more = state.unopened.count > 4 ? " e mais \(state.unopened.count - 4)" : ""
            views.append(text("Por abrir: \(names)\(more)", size: 11, color: .systemYellow))
        }
        let clinic = NSSegmentedControl(labels: ClinicStyle.allCases.map(\.name), trackingMode: .selectOne, target: self, action: #selector(clinicChanged(_:)))
        clinic.controlSize = .small
        clinic.selectedSegment = ClinicStyle.allCases.firstIndex(of: state.clinic) ?? 0
        views.append(row([title("Clique na frase para copiar"), clinic]))
        views += state.lines.map(sentence)
        views.append(separator())

        for (index, option) in state.options.enumerated() {
            let box = NSButton(checkboxWithTitle: option.title, target: self, action: #selector(optionChanged(_:)))
            box.tag = index
            box.state = option.isOn ? .on : .off
            box.controlSize = .small
            box.font = .systemFont(ofSize: 11)
            views.append(box)
        }
        views.append(text(state.finishedToday == 1 ? "Hoje: 1 exame concluído" : "Hoje: \(state.finishedToday) exames concluídos", size: 11, color: .secondaryLabelColor))

        stack.setViews(views, in: .leading)
        stack.layoutSubtreeIfNeeded()
        // Cresce para baixo: o topo fica onde o usuário pôs, a não ser que o painel saísse da tela.
        var top = NSPoint(x: panel.frame.minX, y: panel.frame.maxY)
        panel.setContentSize(NSSize(width: Self.width, height: stack.fittingSize.height))
        if let area = (panel.screen ?? NSScreen.main)?.visibleFrame {
            top.x = max(area.minX, min(top.x, area.maxX - panel.frame.width))
            top.y = min(area.maxY, max(top.y, area.minY + panel.frame.height))
        }
        panel.setFrameTopLeftPoint(top)
    }
}
#endif
