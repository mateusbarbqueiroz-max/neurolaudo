//  NeuroLaudo — onde ficam o exame atual e o anterior na comparação, com um ou mais monitores de imagens.

import Foundation

enum PairRoom {
    struct Place: Equatable, Sendable {
        var current: CGRect
        var prior: CGRect
        /// Os monitores que o par ocupa. Os outros continuam com as séries do exame.
        var screens: [Int]
    }

    /// Quantas vezes maior a imagem precisa ficar para o par sair do monitor em que se lia, ou se dividir entre dois.
    private static let worthwhile = 1.4
    /// E para ficar uma em cima da outra no mesmo monitor, em vez de lado a lado.
    private static let stackable = 1.2

    /// `areas`: o lugar das imagens em cada monitor, da esquerda para a direita. `home`: o da série que se lia.
    ///
    /// As duas ficam lado a lado no monitor em que se lia. Em um monitor em pé, a metade seria uma tira: havendo outro, cada exame ocupa
    /// um, o atual à esquerda; sem outro, o atual fica em cima e o anterior embaixo. Se se lia na tela pequena e há uma bem maior, o par
    /// vai para ela. `hidden`: os monitores em que o laudo está por cima das imagens; havendo outro, o par não fica neles.
    static func frames(areas: [CGRect], home: Int, hidden: Set<Int> = []) -> Place {
        let open = areas.indices.filter { !hidden.contains($0) }
        if !open.isEmpty, open.count < areas.count {
            let free = open.map { areas[$0] }
            let widest = free.indices.max { side(halves(of: free[$0], $0)) < side(halves(of: free[$1], $1)) } ?? 0
            var place = frames(areas: free, home: open.firstIndex(of: home) ?? widest)
            place.screens = place.screens.map { open[$0] }
            return place
        }
        let here = halves(of: areas[home], home)
        var best = here
        for (index, area) in areas.enumerated() where index != home { best = larger(best, halves(of: area, index)) }
        for left in areas.indices {
            for right in areas.indices where right > left {
                best = larger(best, Place(current: areas[left], prior: areas[right], screens: [left, right]))
            }
        }
        if side(best) > worthwhile * side(here) { return best }
        let pile = stack(in: areas[home], home)
        return side(pile) > stackable * side(here) ? pile : here
    }

    /// O atual em cima. A origem da tela é embaixo.
    private static func stack(in area: CGRect, _ screen: Int) -> Place {
        let half = (area.height / 2).rounded()
        return Place(current: CGRect(x: area.minX, y: area.minY + half, width: area.width, height: area.height - half),
                     prior: CGRect(x: area.minX, y: area.minY, width: area.width, height: half), screens: [screen])
    }

    private static func halves(of area: CGRect, _ screen: Int) -> Place {
        let half = (area.width / 2).rounded()
        return Place(current: CGRect(x: area.minX, y: area.minY, width: half, height: area.height),
                     prior: CGRect(x: area.minX + half, y: area.minY, width: area.width - half, height: area.height), screens: [screen])
    }

    /// O lado do maior quadrado que cabe nas duas janelas: a imagem médica é quase sempre quadrada.
    private static func side(_ place: Place) -> Double {
        Double(min(place.current.width, place.current.height, place.prior.width, place.prior.height))
    }

    private static func larger(_ one: Place, _ other: Place) -> Place { side(other) > side(one) ? other : one }
}
