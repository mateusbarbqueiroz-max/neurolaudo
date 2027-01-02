//  NeuroLaudo — o laudo e a lista de exames em um monitor, as imagens em outro: o laudo continua à vista.

import Foundation

/// Uma janela à mostra, de qualquer programa.
struct ScreenWindow: Equatable {
    var number: Int
    /// É do IsiX.
    var isOurs: Bool
    var frame: CGRect
}

/// Ao vir para a frente, o IsiX traz todas as janelas dele: a cada clique em uma imagem e a cada exame que chega, a lista de exames cobria o
/// laudo no outro monitor. Ela volta para onde estava, a não ser que tenha sido ela a escolhida.
struct ReportScreen {
    struct Place: Equatable {
        var window: Int
        /// A janela de outro programa embaixo da qual ela volta.
        var under: Int
    }

    /// As janelas do IsiX, fora dos monitores de imagens, que as de outros programas cobriam. Da mais funda para a mais alta: postas nessa
    /// ordem, continuam uma em cima da outra como estavam.
    let places: [Place]
    /// A lista foi escolhida depois que o IsiX veio para a frente: um clique nas imagens não a esconde.
    private var isListWanted = false

    /// `order`: as janelas antes de o IsiX vir para a frente, a da frente primeiro. `images`: os monitores em que ele põe imagens.
    init(order: [ScreenWindow], images: [CGRect]) {
        places = images.isEmpty ? [] : order.indices.reversed().compactMap { index in
            let window = order[index]
            guard window.isOurs, ScreenOrder.screen(of: window.frame, among: images) == nil,
                  let cover = order[..<index].last(where: { !$0.isOurs && $0.frame.intersects(window.frame) }) else { return nil }
            return Place(window: window.number, under: cover.number)
        }
    }

    /// As janelas que voltam para baixo do laudo com este clique.
    mutating func clicked(_ window: Int, isOnImages: Bool) -> [Place] {
        called(window)
        return isOnImages && !isListWanted ? places : []
    }

    /// Esta janela foi ativada por um comando do IsiX. Devolve se é uma das que voltariam para baixo do laudo.
    @discardableResult
    mutating func called(_ window: Int) -> Bool {
        let isOneOfThem = places.contains { $0.window == window }
        if isOneOfThem { isListWanted = true }
        return isOneOfThem
    }

    /// Um exame abriu: a lista já serviu.
    mutating func opened() -> [Place] {
        isListWanted = false
        return places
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
