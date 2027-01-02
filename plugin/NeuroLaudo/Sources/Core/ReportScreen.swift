//  NeuroLaudo — o laudo e a lista de exames em um monitor, as imagens em outro: o laudo continua à vista.

import Foundation

/// Uma janela à mostra, de qualquer programa.
struct ScreenWindow: Equatable {
    var number: Int
    /// É do IsiX.
    var isOurs: Bool
    var frame: CGRect

    /// Que parte de `area` está atrás de janelas de outros programas, de 0 a 1. `order`: as janelas à mostra, a da frente primeiro.
    static func hidden(_ area: CGRect, behind order: [ScreenWindow]) -> Double {
        let steps = 24
        var count = 0
        for row in 0..<steps {
            for column in 0..<steps {
                let x: CGFloat = area.minX + area.width * (CGFloat(column) + 0.5) / CGFloat(steps)
                let y: CGFloat = area.minY + area.height * (CGFloat(row) + 0.5) / CGFloat(steps)
                if let front = order.first(where: { $0.frame.contains(CGPoint(x: x, y: y)) }), !front.isOurs { count += 1 }
            }
        }
        return Double(count) / Double(steps * steps)
    }
}

/// Ao vir para a frente, o IsiX traz todas as janelas dele: a cada clique em uma imagem e a cada exame que chega, a lista de exames cobria o
/// laudo no outro monitor. Aqui, cada monitor fica como estava, menos aquele em que o usuário clicou.
struct ReportScreen {
    struct Place: Equatable {
        var window: Int
        /// A janela de outro programa embaixo da qual ela volta.
        var under: Int
        /// O monitor em que ela está, entre os de imagens; `nil`: fora deles, como costuma ficar a lista de exames.
        var screen: Int?
    }

    /// As janelas do IsiX que as de outros programas cobriam. Da mais funda para a mais alta: postas nessa ordem, continuam uma em cima da
    /// outra como estavam.
    let covered: [Place]
    /// Os monitores em que o usuário já foi a uma janela do IsiX desde que ele veio para a frente: o que está neles continua à vista.
    private var visited: Set<Int?> = []

    /// `order`: as janelas antes de o IsiX vir para a frente, a da frente primeiro. `images`: os monitores em que ele põe imagens.
    init(order: [ScreenWindow], images: [CGRect]) {
        covered = images.isEmpty ? [] : order.indices.reversed().compactMap { index in
            let window = order[index]
            guard window.isOurs, let cover = order[..<index].last(where: { !$0.isOurs && $0.frame.intersects(window.frame) }) else { return nil }
            return Place(window: window.number, under: cover.number, screen: ScreenOrder.screen(of: window.frame, among: images))
        }
    }

    /// A lista e as outras janelas fora dos monitores de imagens.
    var outside: [Place] { covered.filter { $0.screen == nil } }

    /// As janelas que voltam para baixo do laudo com um clique em `window`, no monitor de imagens `screen`; `nil`: fora deles.
    mutating func clicked(_ window: Int, on screen: Int?) -> [Place] {
        // O painel do complemento também pode estar no monitor do laudo: um clique nele não é ir à lista.
        if screen != nil { visited.insert(screen) } else { called(window, sinceAction: 0) }
        return screen == nil ? [] : covered.filter { !visited.contains($0.screen) }
    }

    /// Esta janela do IsiX passou a ser a ativa. Se foi o usuário que a chamou, devolve-a: as do monitor dela ficam à vista. O macOS também
    /// passa a vez, com atraso, a uma imagem de outro monitor: ali só vale o que vem logo depois de um clique ou de uma tecla (`sinceAction`).
    @discardableResult
    mutating func called(_ window: Int, sinceAction: Double) -> Place? {
        guard let place = covered.first(where: { $0.window == window }), place.screen == nil || sinceAction < 1 else { return nil }
        visited.insert(place.screen)
        return place
    }

    /// Um exame abriu: a lista já serviu, e as imagens novas ficam à vista em todos os monitores delas.
    mutating func opened() -> [Place] {
        visited = Set(covered.map(\.screen)).subtracting([nil])
        return outside
    }
}

/// A lista de exames escondida atrás do laudo em tela cheia (ou em outra mesa do macOS). Quando o IsiX não tem nenhuma janela à mostra, o
/// macOS, ao trazê-lo para a frente, troca a tela cheia pela lista: o laudo sumia a cada exame que chegava. Com uma janela invisível no
/// monitor das imagens, ele não troca.
enum HiddenList {
    /// Onde fica a janela invisível; `nil`: não precisa. Se o monitor da lista também recebe imagens, a troca é para mostrá-las.
    static func anchor(list: CGRect, images: [CGRect]) -> CGPoint? {
        guard let first = images.first, ScreenOrder.screen(of: list, among: images) == nil else { return nil }
        return CGPoint(x: first.midX.rounded(), y: first.midY.rounded())
    }

    /// O usuário chamou o IsiX, por ⌘Tab ou pelo Dock, e quer ver a lista? O link do PACS vem depois de um clique na página, às vezes com
    /// demora. `sinceClick` e `sinceKey`: há quantos segundos foi o último clique e a última tecla.
    static func isCalled(sinceClick: Double, sinceKey: Double, isOnDock: Bool) -> Bool {
        (isOnDock || sinceKey < sinceClick) && min(sinceClick, sinceKey) < 5
    }

    /// O ponteiro está no Dock? `docks`: os monitores em que ele está à mostra; na tela cheia, ele se esconde, e a página vai até a beirada.
    /// A altura cresce para baixo. `side`: o lado em que ele fica. `tile`: o tamanho dos ícones.
    static func isOnDock(_ point: CGPoint, docks: [CGRect], side: String, tile: Double) -> Bool {
        guard let screen = docks.first(where: { $0.contains(point) }) else { return false }
        let room = tile + 40
        switch side {
        case "left": return point.x < screen.minX + room
        case "right": return point.x > screen.maxX - room
        default: return point.y > screen.maxY - room
        }
    }
}

/// Em que monitor saem os avisos e os painéis: no das imagens, e não por cima do laudo.
enum NoticeScreen {
    /// `images`: os monitores das janelas de imagem, da frente para trás. `all`: aqueles em que o IsiX põe imagens. `report`: o do programa que
    /// está na frente, quando não é o IsiX.
    static func choose(images: [Int], all: [Int], report: Int?) -> Int? {
        (images + all).first { $0 != report } ?? images.first ?? all.first
    }
}
