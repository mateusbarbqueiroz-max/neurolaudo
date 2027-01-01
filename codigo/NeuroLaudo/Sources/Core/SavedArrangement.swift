//  NeuroLaudo — a arrumação que o usuário guarda para um tipo de exame: que séries abrem, e em que lugar da tela.

import Foundation

struct SavedArrangement: Equatable, Sendable {
    /// As posições do protocolo que abrem, na ordem das janelas.
    var shown: [String]
    /// As que existiam no exame em que ele guardou e ele deixou de fora. As que não existiam seguem o protocolo de fábrica.
    var leftOut: [String]

    init(shown: [String], leftOut: [String]) {
        self.shown = shown
        self.leftOut = leftOut
    }

    init?(text: String) {
        let parts = text.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false)
            .map { $0.split(separator: "|").map(String.init) }
        guard let first = parts.first, !first.isEmpty else { return nil }
        self.init(shown: first, leftOut: parts.count > 1 ? parts[1] : [])
    }

    var text: String { shown.joined(separator: "|") + "#" + leftOut.joined(separator: "|") }

    static func key(_ protocolID: String) -> String { "NeuroLaudoArrumacao " + protocolID }

    /// O que está na tela agora (`onScreen`) de um exame que tem as posições `available`. O que já estava guardado sobre
    /// posições que este exame não tem continua valendo.
    static func from(_ onScreen: [String], available: [String], before: SavedArrangement?) -> SavedArrangement {
        let known = Set(available)
        return SavedArrangement(shown: onScreen + (before?.shown ?? []).filter { !known.contains($0) },
                                leftOut: available.filter { !onScreen.contains($0) } + (before?.leftOut ?? []).filter { !known.contains($0) })
    }
}

extension ProtocolSelection {
    /// Só o que o usuário escolheu, na ordem dele. Sem nada guardado, ou num exame sem nenhuma das escolhidas, o protocolo de fábrica.
    func arranged(by saved: SavedArrangement?) -> ProtocolSelection {
        guard let saved, saved.shown.contains(where: labels.contains) else { return self }
        let new = labels.filter { !saved.shown.contains($0) && !saved.leftOut.contains($0) }
        let places = (saved.shown + new).compactMap { labels.firstIndex(of: $0) }
        return ProtocolSelection(series: places.map { series[$0] }, missing: missing.filter { !saved.leftOut.contains($0) },
                                 labels: places.map { labels[$0] })
    }
}

/// A ordem de leitura das janelas: tela por tela, de cima para baixo e da esquerda para a direita.
enum ScreenOrder {
    /// Diferença de altura entre janelas da mesma linha, em pontos.
    private static let tolerance = 60.0

    /// A tela em que está a maior parte deste retângulo; `nil` se em nenhuma.
    static func screen(of frame: CGRect, among screens: [CGRect]) -> Int? {
        let shares = screens.map { Double($0.intersection(frame).width) * Double($0.intersection(frame).height) }
        guard let most = shares.max(), most > 0 else { return nil }
        return shares.firstIndex(of: most)
    }

    static func reading(_ windows: [(screen: Int, frame: CGRect)]) -> [Int] {
        // A altura que conta é a de três quartos da janela, como no IsiX: a que ocupa duas linhas fica com a de cima.
        let heights = windows.map { Double($0.frame.minY) + 0.75 * Double($0.frame.height) }
        var order: [Int] = []
        for screen in Set(windows.map(\.screen)).sorted() {
            var rest = windows.indices.filter { windows[$0].screen == screen }
            while let top = rest.map({ heights[$0] }).max() {
                let row = rest.filter { heights[$0] > top - tolerance }.sorted { windows[$0].frame.midX < windows[$1].frame.midX }
                order += row
                rest.removeAll(where: row.contains)
            }
        }
        return order
    }
}
