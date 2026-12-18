//  NeuroLaudo — as frases do texto para o laudo no estilo das máscaras de cada clínica.
//
//  Sabin: máscaras em parágrafos corridos ("Análise:"), por exemplo "Estruturas da linha média
//  sem desvio significativo." DF Star: máscaras em campos ("ACHADOS:"), por exemplo
//  "Sistema ventricular e espaços extra-axiais: dentro dos limites da normalidade."
//  Os modelos das clínicas não ficam no repositório (é público); só o formato das frases.

import Foundation

/// A clínica cujo formato de frase o texto para o laudo segue.
enum ClinicStyle: String, CaseIterable, Sendable {
    case dfStar
    case sabin

    /// A principal, usada até o usuário escolher outra.
    static let standard = ClinicStyle.dfStar

    var name: String {
        switch self {
        case .dfStar: return "DF Star"
        case .sabin: return "Sabin"
        }
    }

    /// A outra clínica, para o comando que troca.
    var other: ClinicStyle { self == .dfStar ? .sabin : .dfStar }
}

/// As frases de cada medida nos dois formatos.
enum ClinicPhrases {
    static func midline(_ r: MidlineShiftResult) -> [ClinicStyle: String] {
        let side = r.side == .indeterminate ? "" : " " + r.side.rawValue
        if r.shiftMM < 0.5 {
            return [.sabin: "Estruturas da linha média sem desvio significativo.",
                    .dfStar: "Estruturas da linha média: centradas, sem desvio mensurável."]
        }
        return [.sabin: "Desvio das estruturas da linha média de \(Fmt.mm(r.shiftMM))\(side).",
                .dfStar: "Estruturas da linha média: desvio de \(Fmt.mm(r.shiftMM))\(side)."]
    }

    static func hematoma(_ r: HematomaResult) -> [ClinicStyle: String] {
        let size = "\(Fmt.number(r.aMM / 10, decimals: 1)) x \(Fmt.number(r.bMM / 10, decimals: 1)) x "
            + "\(Fmt.number(r.cMM / 10, decimals: 1)) cm"
        let volume = "volume estimado de \(Fmt.number(r.volumeML, decimals: 1)) mL (método ABC/2)"
        return [.sabin: "Hematoma medindo \(size), com \(volume).",
                .dfStar: "Hematoma: medindo \(size), com \(volume)."]
    }

    static func evans(_ r: EvansResult) -> [ClinicStyle: String] {
        let value = "índice de Evans de \(Fmt.number(r.index, decimals: 2))"
        let verdict = r.isEnlarged ? "acima de 0,30, sugerindo ventriculomegalia" : "dentro do limite de 0,30"
        return [.sabin: "Índice de Evans de \(Fmt.number(r.index, decimals: 2)) (\(verdict)).",
                .dfStar: "Sistema ventricular: \(value) (\(verdict))."]
    }

    /// A máscara estruturada de EM do Sabin tem a linha "Índice do corpo caloso (1):", com a referência (1).
    static func callosal(_ r: CallosalIndexResult) -> [ClinicStyle: String] {
        let value = Fmt.number(r.index, decimals: 2)
        return [.sabin: "Índice do corpo caloso (1): \(value).",
                .dfStar: "Corpo caloso: índice do corpo caloso de \(value)."]
    }

    /// A máscara de protocolo AVC do Sabin tem a linha "ASPECTS:"; o DF Star usa o mesmo formato de campo.
    static func aspects(affected: Set<String>, side: BrainSide) throws -> [ClinicStyle: String] {
        let value = try Aspects.score(affected: affected)
        let territory = "território da artéria cerebral média \(side.rawValue)"
        let detail: String
        if affected.isEmpty {
            detail = "\(territory), sem sinais de isquemia precoce"
        } else {
            let ordered = Aspects.regions.map(\.code).filter(affected.contains)
            detail = "\(territory); acometimento de: \(ordered.joined(separator: ", "))"
        }
        let sentence = "ASPECTS: \(value) (\(detail))."
        return [.sabin: sentence, .dfStar: sentence]
    }
}
