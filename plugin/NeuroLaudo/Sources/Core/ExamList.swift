//  NeuroLaudo — por onde a lista de exames do IsiX é percorrida à procura do próximo por laudar.

import Foundation

enum ListOrder {
    /// Quantas linhas olhar em cada direção: numa lista de anos, o próximo está perto ou não está.
    static let reach = 200

    /// As linhas a olhar, na ordem: da de baixo de `row` até o fim da lista e, depois, do começo dela até `row`. Sem `row` (o
    /// exame não está na lista, filtrada por um álbum ou por uma busca), todas, do começo.
    static func rows(after row: Int?, count: Int) -> [Int] {
        guard count > 0 else { return [] }
        let current = row.flatMap { (0..<count).contains($0) ? $0 : nil }
        let below = (current.map { $0 + 1 } ?? 0)..<count, above = 0..<(current ?? 0)
        return Array(below.prefix(reach)) + Array(above.prefix(reach))
    }

    /// Um exame sem a marca "ditado" ainda pode estar à espera de laudo? `reported` é a data do que acabou de ser laudado: um mais
    /// de três dias mais antigo que ele é sobra de outra semana, laudada antes ou em outro programa.
    static func mayBeWaiting(_ date: Date?, after reported: Date?) -> Bool {
        guard let date, let reported else { return true }
        return reported.timeIntervalSince(date) <= 3 * 86_400
    }
}
