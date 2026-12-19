//  NeuroLaudo — telas do complemento, com AppKit. Só compila em macOS.
//
//  Este arquivo NÃO é conferido em Linux (não há AppKit lá): a primeira
//  compilação de verdade é a do servidor Mac. Por isso é curto e convencional.

#if canImport(AppKit)
import AppKit

@MainActor final class AppKitPresenter: Presenting {
    private var aspectsPanel: AspectsPanelController?
    /// O exame do painel do ASPECTS; outro exame começa com o painel limpo.
    private var aspectsStudy: String?

    /// Copia um texto para a área de transferência, para colar no laudo.
    static func copy(_ text: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }

    /// Número digitado pelo usuário, aceitando vírgula decimal; 0 se não for número.
    static func parseNumber(_ text: String) -> Double {
        Double(text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")) ?? 0
    }

    func show(_ outcome: MeasureOutcome, in window: NSWindow?) {
        let alert = NSAlert()
        alert.messageText = outcome.title
        if outcome.text.count > 900 {
            // Texto longo (lista de séries, por exemplo): numa área que rola, para o aviso caber na tela.
            alert.informativeText = "Use Copiar para levar o texto inteiro."
            let scroll = NSScrollView(frame: NSRect(x: 0, y: 0, width: 560, height: 340))
            scroll.hasVerticalScroller = true
            scroll.borderType = .bezelBorder
            let view = NSTextView(frame: NSRect(origin: .zero, size: scroll.contentSize))
            view.isEditable = false
            view.isSelectable = true
            view.font = NSFont.monospacedSystemFont(ofSize: NSFont.smallSystemFontSize, weight: .regular)
            // Cresce para baixo com o texto, para a área rolar até o fim.
            view.minSize = NSSize(width: 0, height: scroll.contentSize.height)
            view.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
            view.isVerticallyResizable = true
            view.isHorizontallyResizable = false
            view.textContainer?.containerSize = NSSize(width: scroll.contentSize.width, height: CGFloat.greatestFiniteMagnitude)
            view.textContainer?.widthTracksTextView = true
            view.string = outcome.text
            view.autoresizingMask = [.width]
            scroll.documentView = view
            alert.accessoryView = scroll
        } else {
            alert.informativeText = outcome.text
        }
        // Copiar leva `copyText` quando há (o texto para o laudo, sem as notas); vazio: só Fechar.
        let text = outcome.copyText ?? outcome.text
        if !text.isEmpty { alert.addButton(withTitle: "Copiar") }
        alert.addButton(withTitle: "Fechar")
        if let window, window.isVisible, window.attachedSheet == nil {
            alert.beginSheetModal(for: window) { response in
                guard response == .alertFirstButtonReturn, !text.isEmpty else { return }
                Task { @MainActor in AppKitPresenter.copy(text) }
            }
        } else if alert.runModal() == .alertFirstButtonReturn, !text.isEmpty {
            AppKitPresenter.copy(text)
        }
    }

    func askSliceCount(intervalMM: Double, in window: NSWindow?, completion: @escaping @MainActor @Sendable (Double?) -> Void) {
        let alert = NSAlert()
        alert.messageText = "Volume de hematoma (ABC/2)"
        alert.informativeText = "Em quantos cortes o hematoma aparece? "
            + "O intervalo entre cortes desta série é de \(Fmt.mm(intervalMM))."
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 120, height: 24))
        field.stringValue = "1"
        alert.accessoryView = field
        alert.addButton(withTitle: "Calcular")
        alert.addButton(withTitle: "Cancelar")
        alert.window.initialFirstResponder = field
        if let window, window.isVisible, window.attachedSheet == nil {
            alert.beginSheetModal(for: window) { response in
                Task { @MainActor in
                    completion(response == .alertFirstButtonReturn ? AppKitPresenter.parseNumber(field.stringValue) : nil)
                }
            }
        } else {
            let response = alert.runModal()
            completion(response == .alertFirstButtonReturn ? AppKitPresenter.parseNumber(field.stringValue) : nil)
        }
    }

    func askMTA(in window: NSWindow?, completion: @escaping @MainActor @Sendable (MTAScore?) -> Void) {
        let alert = NSAlert()
        alert.messageText = "Escala de Scheltens (MTA)"
        alert.informativeText = "Nota de cada lado, no coronal oblíquo perpendicular ao hipocampo: "
            + "0 normal; 1 fissura coroide alargada; 2 também corno temporal alargado e perda de altura do hipocampo; "
            + "3 redução moderada; 4 redução acentuada."
        let box = NSView(frame: NSRect(x: 0, y: 0, width: 300, height: 60))
        func row(_ title: String, y: CGFloat) -> NSPopUpButton {
            let label = NSTextField(labelWithString: title)
            label.frame = NSRect(x: 0, y: y + 3, width: 140, height: 20)
            let popup = NSPopUpButton(frame: NSRect(x: 150, y: y, width: 80, height: 26), pullsDown: false)
            popup.addItems(withTitles: MTAScore.range.map(String.init))
            popup.setAccessibilityLabel(title)
            box.addSubview(label)
            box.addSubview(popup)
            return popup
        }
        let right = row("Hipocampo direito", y: 32)
        let left = row("Hipocampo esquerdo", y: 0)
        alert.accessoryView = box
        alert.addButton(withTitle: "Pronto")
        alert.addButton(withTitle: "Cancelar")
        if let window, window.isVisible, window.attachedSheet == nil {
            alert.beginSheetModal(for: window) { response in
                Task { @MainActor in
                    completion(response == .alertFirstButtonReturn
                               ? MTAScore(left: left.indexOfSelectedItem, right: right.indexOfSelectedItem) : nil)
                }
            }
        } else {
            let response = alert.runModal()
            completion(response == .alertFirstButtonReturn
                       ? MTAScore(left: left.indexOfSelectedItem, right: right.indexOfSelectedItem) : nil)
        }
    }

    func showAspects(for study: String?, note: String, onChange: @escaping @MainActor @Sendable (AspectsChoice?) -> String) {
        if aspectsPanel == nil { aspectsPanel = AspectsPanelController() }
        // Outro exame, ou nenhum identificado: começa do zero.
        if study == nil || study != aspectsStudy { aspectsPanel?.reset() }
        aspectsStudy = study
        aspectsPanel?.onChange = onChange
        aspectsPanel?.note = note
        aspectsPanel?.showWindow(nil)
        aspectsPanel?.window?.makeKeyAndOrderFront(nil)
    }

    func closeAll() {
        aspectsPanel?.close()
        aspectsPanel = nil
        aspectsStudy = nil
    }
}

/// Painel flutuante com as dez regiões do ASPECTS e a frase pronta para o laudo. Cada mudança
/// também vai para o texto para o laudo do exame.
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
        let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 540, height: 470),
                            styleMask: [.titled, .closable, .utilityWindow], backing: .buffered, defer: true)
        panel.title = "ASPECTS"
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        super.init(window: panel)
        buildContent(in: panel)
        update()
        panel.center()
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
        let stack = NSStackView(views: [sidePopup, hint, columns, scoreLabel, sentenceLabel, buttons, noteLabel])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 12
        stack.edgeInsets = NSEdgeInsets(top: 16, left: 16, bottom: 16, right: 16)
        panel.contentView = stack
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
