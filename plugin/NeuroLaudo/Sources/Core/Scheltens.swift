//  NeuroLaudo — escala visual de atrofia temporal medial (MTA) de Scheltens.
//
//  A nota (0 a 4 de cada lado, no coronal oblíquo perpendicular ao hipocampo) é dada pelo
//  radiologista; o NeuroLaudo só escreve a frase. A partir da nota 2 já há perda de altura do
//  hipocampo, por isso a frase fala em redução volumétrica a partir de 2, como a máscara do Sabin
//  ("Redução volumétrica dos hipocampos pela análise qualitativa (MTA [ ] pela escala de Scheltens).").
//  O corte para a idade fica com quem lauda (ver `ageNote`).

import Foundation

struct MTAScore: Equatable, Sendable {
    static let range = 0...4
    /// Nota a partir da qual o hipocampo já perdeu altura.
    static let reducedFrom = 2
    /// Referência usual para a idade, mostrada ao radiologista e fora do texto do laudo.
    static let ageNote = "Referência usual para a idade: anormal a partir de 2 antes dos 75 anos "
        + "e a partir de 3 aos 75 anos ou mais."

    let left: Int
    let right: Int

    init?(left: Int, right: Int) {
        guard Self.range.contains(left), Self.range.contains(right) else { return nil }
        self.left = left
        self.right = right
    }

    /// "MTA 2 bilateralmente" ou "MTA 3 à direita e 1 à esquerda".
    var scores: String {
        left == right ? "MTA \(left) bilateralmente" : "MTA \(right) à direita e \(left) à esquerda"
    }

    var summary: String { "Escala de Scheltens (MTA): direita \(right), esquerda \(left)." }

    /// "dos hipocampos", "do hipocampo direito" ou "do hipocampo esquerdo"; `nil` se nenhum está reduzido.
    private var reducedSide: String? {
        switch (right >= Self.reducedFrom, left >= Self.reducedFrom) {
        case (true, true): return "dos hipocampos"
        case (true, false): return "do hipocampo direito"
        case (false, true): return "do hipocampo esquerdo"
        case (false, false): return nil
        }
    }

    var styled: [ClinicStyle: String] {
        if let side = reducedSide {
            let dfSide = side == "dos hipocampos" ? "redução volumétrica" : "redução volumétrica " + side
            return [.sabin: "Redução volumétrica \(side) pela análise qualitativa (\(scores) pela escala de Scheltens).",
                    .dfStar: "Hipocampos: \(dfSide) pela análise visual (\(scores), escala de Scheltens)."]
        }
        return [.sabin: "Hipocampos com volume preservado pela análise qualitativa (\(scores) pela escala de Scheltens).",
                .dfStar: "Hipocampos: volume preservado pela análise visual (\(scores), escala de Scheltens)."]
    }

    var entry: ReportEntry { ReportEntry(kind: .mta, sentence: summary, styled: styled) }
}
