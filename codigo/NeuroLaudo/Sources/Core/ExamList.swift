//  NeuroLaudo — por onde a lista de exames do IsiX é percorrida à procura do próximo por laudar.

enum ListOrder {
    /// Quantas linhas olhar em cada direção: numa lista de anos, o próximo está perto ou não está.
    static let reach = 400

    /// As linhas a olhar, na ordem: da de baixo de `row` até o fim da lista e, depois, do começo dela até `row`. Sem `row` (o
    /// exame não está na lista, filtrada por um álbum ou por uma busca), todas, do começo.
    static func rows(after row: Int?, count: Int) -> [Int] {
        guard count > 0 else { return [] }
        let current = row.flatMap { (0..<count).contains($0) ? $0 : nil }
        let below = (current.map { $0 + 1 } ?? 0)..<count, above = 0..<(current ?? 0)
        return Array(below.prefix(reach)) + Array(above.prefix(reach))
    }
}
