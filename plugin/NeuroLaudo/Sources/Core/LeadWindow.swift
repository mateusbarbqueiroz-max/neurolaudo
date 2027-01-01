//  NeuroLaudo — com imagens em dois monitores, qual janela continua ativa depois de um arranjo.

/// O macOS avisa com atraso que o monitor em uso mudou, e ativa a janela da frente desse monitor: a barra de ferramentas de outra série,
/// que passa a vez à imagem dela. A tecla seguinte valeria para a série errada.
struct LeadWindow {
    /// Por quanto tempo depois do arranjo, e quantas vezes: nunca uma disputa sem fim com o macOS.
    static let duration = 10.0, limit = 3

    /// Quando o arranjo escolheu a janela, em segundos.
    var since: Double
    /// Quantas vezes ela já recebeu a vez de volta.
    var returns = 0

    /// Outra janela do mesmo arranjo, em outro monitor, ficou ativa agora, sem que ninguém a escolhesse. `sinceClick` e `sinceShortcut`:
    /// há quantos segundos foi o último clique e a última tecla com ⌘.
    func isStray(now: Double, sinceClick: Double, sinceShortcut: Double?) -> Bool {
        let elapsed = now - since
        guard returns < Self.limit, elapsed < Self.duration else { return false }
        return sinceClick > elapsed && (sinceShortcut ?? .infinity) > elapsed
    }
}
