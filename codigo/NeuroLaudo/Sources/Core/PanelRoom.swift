//  NeuroLaudo — o lugar das imagens quando o painel fixo está na tela: ao lado dele, e não embaixo.
//  O IsiX já deixa escolher em que parte da tela ele põe as imagens (menu Visualizador 2D › Área da tela). O complemento estreita essa
//  parte enquanto o painel está à mostra e depois devolve a escolha do usuário.

import Foundation

/// A parte da tela que o IsiX usa para as imagens, em frações da área visível, com a origem embaixo à esquerda.
struct ScreenFractions: Equatable, Sendable {
    var x: Double, y: Double, width: Double, height: Double

    /// Como o IsiX guarda. O que falta vale a tela inteira.
    init(values: [String: Double]) {
        x = values["x"] ?? 0
        y = values["y"] ?? 0
        width = values["width"] ?? 1
        height = values["height"] ?? 1
    }

    init(_ area: CGRect, in visible: CGRect) {
        x = Double((area.minX - visible.minX) / visible.width)
        y = Double((area.minY - visible.minY) / visible.height)
        width = Double(area.width / visible.width)
        height = Double(area.height / visible.height)
    }

    var values: [String: Double] { ["x": x, "y": y, "width": width, "height": height] }
    var isWhole: Bool { isClose(to: ScreenFractions(values: [:])) }

    /// A mesma diferença que o IsiX ignora.
    func isClose(to other: ScreenFractions) -> Bool {
        zip([x, y, width, height], [other.x, other.y, other.width, other.height]).allSatisfy { abs($0 - $1) <= 0.0005 }
    }

    func rect(in visible: CGRect) -> CGRect {
        CGRect(x: Double(visible.minX) + x * Double(visible.width), y: Double(visible.minY) + y * Double(visible.height),
               width: width * Double(visible.width), height: height * Double(visible.height))
    }
}

/// O que o complemento mudou na área de uma tela.
struct ScreenReservation: Equatable, Sendable {
    /// A escolha do usuário, para devolver.
    var own: ScreenFractions
    /// O que o complemento pôs no lugar.
    var written: ScreenFractions

    var numbers: [Double] { [own, written].flatMap { [$0.x, $0.y, $0.width, $0.height] } }

    init(own: ScreenFractions, written: ScreenFractions) {
        self.own = own
        self.written = written
    }

    init?(numbers: [Double]) {
        guard numbers.count == 8 else { return nil }
        let parts = stride(from: 0, to: 8, by: 4).map { first in
            ScreenFractions(values: Dictionary(uniqueKeysWithValues: zip(["x", "y", "width", "height"], numbers[first..<first + 4])))
        }
        self.init(own: parts[0], written: parts[1])
    }
}

enum PanelRoom {
    /// Espaço entre o painel e as imagens, em pontos.
    private static let gap: CGFloat = 8
    /// Se sobra menos do que isto da largura, o painel está no meio das imagens, e foi o usuário que o pôs ali.
    private static let smallest: CGFloat = 0.6

    /// O que sobra de `area` ao lado do painel; `nil` se ele não cobre nada dela ou está no meio.
    static func area(_ area: CGRect, beside panel: CGRect) -> CGRect? {
        guard area.width > 0, area.intersects(panel) else { return nil }
        let left = panel.minX - gap - area.minX, right = area.maxX - panel.maxX - gap
        guard max(left, right) >= smallest * area.width else { return nil }
        return left >= right ? CGRect(x: area.minX, y: area.minY, width: left, height: area.height)
            : CGRect(x: panel.maxX + gap, y: area.minY, width: right, height: area.height)
    }

    /// A área para pedir ao IsiX em uma tela. `current`: a de agora; `before`: o que o complemento já tinha mudado; `panel`: onde
    /// está o painel, ou `nil` se ele está fechado.
    static func plan(visible: CGRect, current: ScreenFractions, before: ScreenReservation?,
                     panel: CGRect?) -> (area: ScreenFractions, reservation: ScreenReservation?) {
        // Se a área não é mais a que o complemento pôs, o usuário escolheu outra no menu: é ela que vale.
        let own = before.map { $0.written.isClose(to: current) ? $0.own : current } ?? current
        guard let panel, let room = area(own.rect(in: visible), beside: panel) else { return (own, nil) }
        let written = ScreenFractions(room, in: visible)
        return (written, ScreenReservation(own: own, written: written))
    }
}
