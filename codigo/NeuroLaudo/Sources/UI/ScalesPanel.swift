//  NeuroLaudo — painel das escalas visuais. Dá para usar só o teclado: cada número dá a nota da linha e passa para a
//  próxima; Enter copia e fecha. Só compila em macOS.

#if canImport(AppKit)
import AppKit

@MainActor final class ScalesPanelController: NSObject, NSWindowDelegate {
    private struct Row {
        var title: String
        /// Índice da explicação em `VisualScales.help`.
        var help: Int
        var last: Int
        var path: WritableKeyPath<VisualScales, Int?>
        var marker: NSTextField
        var control: NSSegmentedControl
    }

    private let panel = KeyPanel(title: "Escalas visuais", size: NSSize(width: 460, height: 380))
    private var rows: [Row] = []
    private var current = 0
    private var scales = VisualScales()
    private let helpLabel = NSTextField(wrappingLabelWithString: "")
    private var onChange: (@MainActor @Sendable (VisualScales) -> Void)?
    private var onDone: (@MainActor @Sendable (VisualScales) -> Void)?

    override init() {
        super.init()
        let list: [(String, Int, Int, WritableKeyPath<VisualScales, Int?>)] = [
            ("Fazekas periventricular", 0, 3, \.fazekasPeriventricular), ("Fazekas profunda", 1, 3, \.fazekasDeep),
            ("Atrofia global (GCA)", 2, 3, \.gca), ("MTA direita", 4, 4, \.mtaRight), ("MTA esquerda", 4, 4, \.mtaLeft),
            ("Koedam direita", 3, 3, \.koedamRight), ("Koedam esquerda", 3, 3, \.koedamLeft),
        ]
        let grid = NSGridView(numberOfColumns: 3, rows: 0)
        grid.rowSpacing = 8
        grid.columnSpacing = 10
        for (index, item) in list.enumerated() {
            let marker = NSTextField(labelWithString: "")
            marker.textColor = .controlAccentColor
            marker.translatesAutoresizingMaskIntoConstraints = false
            marker.widthAnchor.constraint(equalToConstant: 12).isActive = true
            let control = NSSegmentedControl(labels: (0...item.2).map(String.init), trackingMode: .selectOne, target: self, action: #selector(clicked(_:)))
            control.tag = index
            for segment in 0...item.2 { control.setWidth(44, forSegment: segment) }
            control.setAccessibilityLabel(item.0)
            grid.addRow(with: [marker, NSTextField(labelWithString: item.0), control])
            rows.append(Row(title: item.0, help: item.1, last: item.2, path: item.3, marker: marker, control: control))
        }
        helpLabel.preferredMaxLayoutWidth = 420
        helpLabel.textColor = .secondaryLabelColor
        // Altura fixa: a explicação muda de tamanho e o painel não pode pular.
        helpLabel.translatesAutoresizingMaskIntoConstraints = false
        helpLabel.heightAnchor.constraint(equalToConstant: 52).isActive = true
        let done = NSButton(title: "Copiar e fechar", target: self, action: #selector(finish(_:)))
        done.keyEquivalent = "\r"
        let clear = NSButton(title: "Limpar", target: self, action: #selector(clear(_:)))
        let buttons = NSStackView(views: [done, clear])
        buttons.spacing = 12
        let hint = NSTextField(wrappingLabelWithString: "Teclado: número dá a nota e desce; ↑ ↓ mudam de linha; Apagar limpa a linha; Enter copia e fecha.")
        hint.preferredMaxLayoutWidth = 420
        hint.font = .systemFont(ofSize: 11)
        hint.textColor = .tertiaryLabelColor
        let stack = NSStackView(views: [grid, helpLabel, buttons, hint])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 12
        stack.edgeInsets = NSEdgeInsets(top: 16, left: 16, bottom: 14, right: 16)
        panel.contentView = stack
        panel.settle(name: "NeuroLaudoEscalas")
        panel.delegate = self
        panel.onKey = { [weak self] letter, code in self?.key(letter, code) ?? false }
    }

    func show(_ start: VisualScales, onChange: @escaping @MainActor @Sendable (VisualScales) -> Void,
              onDone: @escaping @MainActor @Sendable (VisualScales) -> Void) {
        scales = start
        self.onChange = onChange
        self.onDone = onDone
        current = rows.firstIndex { scales[keyPath: $0.path] == nil } ?? 0
        refresh()
        panel.makeKeyAndOrderFront(nil)
    }

    func close() {
        forget()
        panel.orderOut(nil)
    }

    func windowWillClose(_ notification: Notification) { forget() }

    private func forget() {
        onChange = nil
        onDone = nil
    }

    private func refresh() {
        for (index, row) in rows.enumerated() {
            row.marker.stringValue = index == current ? "▸" : ""
            row.control.selectedSegment = scales[keyPath: row.path] ?? -1
        }
        let help = VisualScales.help[rows[current].help]
        helpLabel.stringValue = help.scale + ": " + help.text + "."
    }

    private func give(_ grade: Int?, to index: Int) {
        scales[keyPath: rows[index].path] = grade
        current = grade == nil ? index : min(index + 1, rows.count - 1)
        refresh()
        onChange?(scales)
    }

    private func key(_ letter: String, _ code: UInt16) -> Bool {
        switch code {
        case KeyPanel.Code.escape: panel.performClose(nil)
        case KeyPanel.Code.up: current = max(current - 1, 0); refresh()
        case KeyPanel.Code.down, KeyPanel.Code.tab: current = min(current + 1, rows.count - 1); refresh()
        case KeyPanel.Code.delete: give(nil, to: current)
        case let code where KeyPanel.Code.enter.contains(code): finish(nil)
        default:
            guard let grade = Int(letter), (0...rows[current].last).contains(grade) else { return false }
            give(grade, to: current)
        }
        return true
    }

    @objc private func clicked(_ sender: NSSegmentedControl) { give(sender.selectedSegment, to: sender.tag) }

    @objc private func clear(_ sender: Any?) {
        scales = VisualScales()
        current = 0
        refresh()
        onChange?(scales)
    }

    @objc private func finish(_ sender: Any?) {
        let done = onDone
        close()
        done?(scales)
    }
}
#endif
