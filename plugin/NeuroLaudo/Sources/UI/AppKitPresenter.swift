//  NeuroLaudo — telas do complemento, com AppKit. Só compila em macOS.
//
//  Este arquivo NÃO é conferido em Linux (não há AppKit lá): a primeira
//  compilação de verdade é a do servidor Mac. Por isso é curto e convencional.

#if canImport(AppKit)
import AppKit

@MainActor final class AppKitPresenter: Presenting {
    private let notice = NoticeHUD()
    private let keys = KeysHUD()
    private var palette: PalettePanel?
    private var scales: ScalesPanelController?
    private var results: [ResultWindow] = []
    private var aspectsPanel: AspectsPanelController?
    /// O exame do painel do ASPECTS; outro exame começa com o painel limpo.
    private var aspectsStudy: String?

    /// Copia um texto para a área de transferência, para colar no laudo.
    static func copy(_ text: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }

    func hideNotice() { notice.hide() }

    func copy(_ text: String) { Self.copy(text) }

    func show(_ outcome: MeasureOutcome, in window: NSWindow?) {
        keys.hide()
        if outcome.style == .window {
            results.removeAll { !$0.isVisible }
            let result = ResultWindow(outcome)
            results.append(result)
            result.show()
            return
        }
        if let text = outcome.copied { Self.copy(text) }
        notice.show(outcome, near: window)
    }

    func showKeys(for seconds: TimeInterval?, in window: NSWindow?) {
        guard let seconds else { return keys.hide() }
        notice.hide()
        keys.present(near: window, for: seconds)
    }

    func askScales(_ start: VisualScales, in window: NSWindow?, onDone: @escaping @MainActor @Sendable (VisualScales) -> Void) {
        let panel = scales ?? ScalesPanelController()
        scales = panel
        panel.show(start, onDone: onDone)
    }

    func showAspects(for study: String?, note: String, onChange: @escaping @MainActor @Sendable (AspectsChoice?) -> String) {
        if aspectsPanel == nil { aspectsPanel = AspectsPanelController() }
        // Outro exame, ou nenhum identificado: começa do zero.
        if study == nil || study != aspectsStudy { aspectsPanel?.reset() }
        aspectsStudy = study
        aspectsPanel?.onChange = onChange
        aspectsPanel?.note = note
        aspectsPanel?.window?.makeKeyAndOrderFront(nil)
    }

    // MARK: painel

    var isPanelVisible: Bool { palette?.isVisible ?? false }

    func showPanel(_ state: PanelState, actions: PanelActions) {
        let panel = palette ?? PalettePanel()
        palette = panel
        panel.show(state, actions: actions)
    }

    func updatePanel(_ state: PanelState) { palette?.update(state) }
    func hidePanel() { palette?.hide() }

    func closeAll() {
        notice.hide()
        keys.hide()
        palette?.hide()
        scales?.close()
        results.forEach { $0.close() }
        results = []
        aspectsPanel?.close()
        aspectsPanel = nil
        aspectsStudy = nil
    }
}

/// Um texto longo (ajuda, relatório da volumetria), em janela que espera ser fechada e não trava o resto.
@MainActor final class ResultWindow: NSObject {
    private let panel: KeyPanel
    private let text: String

    var isVisible: Bool { panel.isVisible }

    init(_ outcome: MeasureOutcome) {
        text = outcome.copied ?? ""
        panel = KeyPanel(title: outcome.title, size: NSSize(width: 660, height: 420))
        super.init()
        panel.styleMask.insert(.resizable)
        let scroll = NSTextView.scrollableTextView()
        if let view = scroll.documentView as? NSTextView {
            view.isEditable = false
            view.font = .monospacedSystemFont(ofSize: 12.5, weight: .regular)
            view.textContainerInset = NSSize(width: 10, height: 10)
            view.string = outcome.text
        }
        let copy = NSButton(title: "Copiar", target: self, action: #selector(copyText(_:)))
        copy.isHidden = text.isEmpty
        let close = NSButton(title: "Fechar", target: self, action: #selector(closeWindow(_:)))
        close.keyEquivalent = "\r"
        let buttons = NSStackView(views: [copy, close])
        buttons.spacing = 12
        let stack = NSStackView(views: [scroll, buttons])
        stack.orientation = .vertical
        stack.alignment = .trailing
        stack.spacing = 10
        stack.edgeInsets = NSEdgeInsets(top: 0, left: 0, bottom: 12, right: 12)
        panel.contentView = stack
        NSLayoutConstraint.activate([scroll.leadingAnchor.constraint(equalTo: stack.leadingAnchor),
                                     scroll.trailingAnchor.constraint(equalTo: stack.trailingAnchor)])
        // Uma linha de texto por linha da tela, até o limite: a ajuda aparece inteira, sem rolar.
        let lines = outcome.text.components(separatedBy: "\n")
        let longest = CGFloat(lines.map(\.count).max() ?? 0)
        panel.setContentSize(NSSize(width: min(max(longest * 7.7 + 40, 460), 860), height: min(max(CGFloat(lines.count) * 16 + 90, 180), 720)))
        panel.onKey = { [weak self] _, code in
            guard code == KeyPanel.Code.escape else { return false }
            self?.close()
            return true
        }
        panel.center()
    }

    /// Com outro programa na frente, aparece sem tirar o foco dele.
    func show() {
        if NSApp.isActive { panel.makeKeyAndOrderFront(nil) } else { panel.orderFrontRegardless() }
    }

    func close() { panel.orderOut(nil) }

    @objc private func copyText(_ sender: Any?) {
        AppKitPresenter.copy(text)
        close()
    }

    @objc private func closeWindow(_ sender: Any?) { close() }
}

/// Painel flutuante com as dez regiões do ASPECTS e a frase pronta para o laudo. Cada mudança também vai para o texto
/// para o laudo do exame. Pelo teclado: 1 a 6 marcam M1 a M6; C, L, K e I, as outras; D e E, o lado; Enter copia e fecha.
@MainActor final class AspectsPanelController: NSWindowController {
    private var boxes: [(code: String, button: NSButton)] = []
    private let sidePopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let scoreLabel = NSTextField(labelWithString: "ASPECTS 10")
    private let sentenceLabel = NSTextField(wrappingLabelWithString: "")
    private let noteLabel = NSTextField(wrappingLabelWithString: "")
    /// Avisado a cada mudança feita pelo usuário (o que foi marcado) e quando ele limpa o painel (`nil`);
    /// devolve o aviso a mostrar (para que exame foi a pontuação, ou por que não foi guardada).
    var onChange: (@MainActor @Sendable (AspectsChoice?) -> String)?

    /// O aviso embaixo do painel.
    var note: String {
        get { noteLabel.stringValue }
        set { noteLabel.stringValue = newValue }
    }

    init() {
        let panel = KeyPanel(title: "ASPECTS", size: NSSize(width: 540, height: 470))
        super.init(window: panel)
        buildContent(in: panel)
        update()
        panel.center()
        panel.setFrameAutosaveName("NeuroLaudoASPECTS")
        panel.onKey = { [weak self] letter, code in self?.key(letter, code) ?? false }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) não é usado")
    }

    private func buildContent(in panel: NSPanel) {
        sidePopup.addItems(withTitles: ["Território da ACM direita", "Território da ACM esquerda"])
        sidePopup.target = self
        sidePopup.action = #selector(changed(_:))

        let left = NSStackView()
        let right = NSStackView()
        for column in [left, right] {
            column.orientation = .vertical
            column.alignment = .leading
            column.spacing = 6
        }
        for (index, region) in Aspects.regions.enumerated() {
            let button = NSButton(checkboxWithTitle: "\(region.code) — \(region.name)", target: self, action: #selector(changed(_:)))
            boxes.append((region.code, button))
            (index < 5 ? left : right).addArrangedSubview(button)
        }
        let columns = NSStackView(views: [left, right])
        columns.orientation = .horizontal
        columns.alignment = .top
        columns.spacing = 24

        scoreLabel.font = NSFont.boldSystemFont(ofSize: 20)
        sentenceLabel.preferredMaxLayoutWidth = 400
        sentenceLabel.isSelectable = true
        noteLabel.preferredMaxLayoutWidth = 400
        noteLabel.textColor = .secondaryLabelColor

        let copyButton = NSButton(title: "Copiar frase", target: self, action: #selector(copySentence(_:)))
        let clearButton = NSButton(title: "Limpar", target: self, action: #selector(clear(_:)))
        let buttons = NSStackView(views: [copyButton, clearButton])
        buttons.orientation = .horizontal
        buttons.spacing = 12

        let hint = NSTextField(labelWithString: "Marque as regiões com sinais de isquemia precoce:")
        let keys = NSTextField(labelWithString: "Teclado: 1 a 6 = M1 a M6; C, L, K (cápsula), I; D/E = lado; Enter copia e fecha.")
        keys.font = .systemFont(ofSize: 11)
        keys.textColor = .tertiaryLabelColor
        let stack = NSStackView(views: [sidePopup, hint, columns, scoreLabel, sentenceLabel, buttons, noteLabel, keys])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 12
        stack.edgeInsets = NSEdgeInsets(top: 16, left: 16, bottom: 16, right: 16)
        panel.contentView = stack
    }

    /// As teclas de cada região. K é a cápsula interna (IC), porque I é a ínsula.
    private static let regionKeys = ["c": "C", "l": "L", "k": "IC", "i": "I", "1": "M1", "2": "M2", "3": "M3", "4": "M4", "5": "M5", "6": "M6"]

    private func key(_ letter: String, _ code: UInt16) -> Bool {
        if code == KeyPanel.Code.escape { close(); return true }
        if KeyPanel.Code.enter.contains(code) { copySentence(nil); close(); return true }
        if letter == "d" || letter == "e" {
            sidePopup.selectItem(at: letter == "d" ? 0 : 1)
        } else if let region = Self.regionKeys[letter], let box = boxes.first(where: { $0.code == region })?.button {
            box.state = box.state == .on ? .off : .on
        } else {
            return false
        }
        changed(nil)
        return true
    }

    private var affected: Set<String> {
        Set(boxes.filter { $0.button.state == .on }.map(\.code))
    }

    private var side: BrainSide {
        sidePopup.indexOfSelectedItem == 1 ? .left : .right
    }

    private func update() {
        scoreLabel.stringValue = "ASPECTS \(10 - affected.count)"
        sentenceLabel.stringValue = (try? Aspects.summary(affected: affected, side: side)) ?? ""
    }

    /// Volta ao começo sem avisar ninguém: outro exame.
    func reset() {
        for box in boxes { box.button.state = .off }
        sidePopup.selectItem(at: 0)
        update()
    }

    @objc private func changed(_ sender: Any?) {
        update()
        if let onChange { note = onChange(AspectsChoice(affected: affected, side: side)) }
    }

    @objc private func copySentence(_ sender: Any?) {
        AppKitPresenter.copy(sentenceLabel.stringValue)
        if let onChange { note = onChange(AspectsChoice(affected: affected, side: side)) }
    }

    @objc private func clear(_ sender: Any?) {
        reset()
        if let onChange { note = onChange(nil) }
    }
}
#endif
