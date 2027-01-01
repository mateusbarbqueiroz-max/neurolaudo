//  NeuroLaudo — ASPECTS (Alberta Stroke Program Early CT Score).

import Foundation

struct AspectsRegion: Equatable, Sendable {
    var code: String
    var name: String
}

enum BrainSide: String, CaseIterable, Sendable {
    case right = "direita"
    case left = "esquerda"
}

enum Aspects {
    /// As dez regiões do território da artéria cerebral média.
    static let regions: [AspectsRegion] = [
        AspectsRegion(code: "C", name: "Caudado"),
        AspectsRegion(code: "L", name: "Núcleo lentiforme"),
        AspectsRegion(code: "IC", name: "Cápsula interna"),
        AspectsRegion(code: "I", name: "Ínsula"),
        AspectsRegion(code: "M1", name: "Córtex anterior da ACM"),
        AspectsRegion(code: "M2", name: "Córtex lateral à ínsula"),
        AspectsRegion(code: "M3", name: "Córtex posterior da ACM"),
        AspectsRegion(code: "M4", name: "Córtex anterior, supraganglionar"),
        AspectsRegion(code: "M5", name: "Córtex lateral, supraganglionar"),
        AspectsRegion(code: "M6", name: "Córtex posterior, supraganglionar"),
    ]

    /// 10 menos um ponto por região com sinais de isquemia precoce.
    static func score(affected: Set<String>) throws -> Int {
        let valid = Set(regions.map(\.code))
        let unknown = affected.subtracting(valid)
        guard unknown.isEmpty else {
            throw MeasureError.invalidValue("região de ASPECTS desconhecida: \(unknown.sorted().joined(separator: ", "))")
        }
        return 10 - affected.count
    }

    /// O território, com uma lacuna no lugar do lado que não foi escolhido.
    static func territory(_ side: BrainSide?) -> String { "território da artéria cerebral média \(side?.rawValue ?? "___")" }

    /// Frase pronta para o laudo.
    static func summary(affected: Set<String>, side: BrainSide?) throws -> String {
        let value = try score(affected: affected), territory = territory(side)
        guard !affected.isEmpty else {
            return "ASPECTS 10 no \(territory) (sem sinais de isquemia precoce)."
        }
        let ordered = regions.map(\.code).filter(affected.contains)
        return "ASPECTS \(value) no \(territory) (acometimento de: \(ordered.joined(separator: ", ")))."
    }
}

/// O que o usuário marcou no painel: as regiões acometidas e o lado; `nil` enquanto ele não escolhe o lado.
struct AspectsChoice: Equatable, Sendable {
    var affected: Set<String>
    var side: BrainSide?

    var sentence: String { (try? Aspects.summary(affected: affected, side: side)) ?? "" }
    var styled: [ClinicStyle: String] { (try? ClinicPhrases.aspects(affected: affected, side: side)) ?? [:] }
    func sentence(for style: ClinicStyle) -> String { styled[style] ?? sentence }
}
