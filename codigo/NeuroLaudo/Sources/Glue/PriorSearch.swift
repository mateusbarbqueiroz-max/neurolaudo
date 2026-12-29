//  NeuroLaudo — procura no PACS o exame anterior que não está neste Mac.
//
//  Pergunta aos servidores da lista do IsiX (Settings › Locations) pelos exames do paciente. Sozinho, só quando o exame acabou de
//  vir do PACS, que então está ao alcance; nos outros casos, quando o usuário pede a comparação (U). Trazer é sempre a pedido.

import Foundation
import IsiXPluginKit

@MainActor final class PriorSearch {
    enum Answer: Sendable {
        case found(RemoteStudy)
        /// Os servidores responderam, e não há exame anterior a trazer.
        case nothing
        /// Nenhum servidor respondeu.
        case silent
    }

    /// Uma busca à espera dos servidores.
    private struct Question {
        var exam: IsiXStudy
        var pending: Int
        /// O que já responderam; `nil`: nenhum respondeu.
        var found: [RemoteStudy]?
        var then: [@MainActor @Sendable (Answer) -> Void]
    }

    private let context: IsiXPluginContext
    private let now: () -> Date
    private var questions: [String: Question] = [:]
    /// O exame anterior de cada exame, segundo o PACS.
    private var known: [String: RemoteStudy] = [:]
    /// Exames sobre os quais se perguntou, e os que tiveram resposta.
    private(set) var asked: Set<String> = []
    private var answered: Set<String> = []
    /// Exames pedidos ao PACS: para comparar com qual, e quando.
    private var requested: [String: (study: String, at: Date)] = [:]
    /// Um pedido sem nenhuma imagem depois deste tempo pode ser repetido.
    static let patience: TimeInterval = 30
    /// Com uma resposta sem exame anterior, os outros servidores têm mais este tempo. Um servidor desligado demora a desistir.
    var grace: TimeInterval = 5
    /// As perguntas da última busca, para os testes esperarem por elas.
    private(set) var tasks: [Task<Void, Never>] = []

    init(context: IsiXPluginContext, now: @escaping () -> Date) {
        self.context = context
        self.now = now
    }

    /// O PACS já respondeu sobre este exame.
    func isAnswered(_ study: String) -> Bool { answered.contains(study) }

    /// O exame anterior de `study` que o PACS disse ter; pode já ter vindo.
    func prior(of study: String) -> RemoteStudy? { known[study] }

    /// Procura o exame anterior de `study`. Falso se não há a quem perguntar.
    @discardableResult
    func search(_ study: String, then: @escaping @MainActor @Sendable (Answer) -> Void) -> Bool {
        guard questions[study] == nil else {
            questions[study]?.then.append(then)
            return true
        }
        guard let database = try? context.database(), let exam = (try? database.study(withInstanceUID: study)) ?? nil,
              let id = exam.patientID, !id.isEmpty, let network = try? context.network(),
              let servers = try? network.nodes().filter(\.acceptsQuery), !servers.isEmpty else { return false }
        questions[study] = Question(exam: exam, pending: servers.count, then: [then])
        asked.insert(study)
        // Todos ao mesmo tempo: o primeiro que tem o exame anterior basta.
        tasks = servers.map { server in
            Task { @MainActor [weak self] in
                let answer = try? await network.find(IsiXNetworkQuery(level: .study, patientID: id), on: server.id)
                self?.received(answer?.compactMap { RemoteStudy($0.values, server: server.name) }, for: study)
            }
        }
        return true
    }

    private func received(_ answer: [RemoteStudy]?, for study: String) {
        guard var question = questions[study] else { return }
        question.pending -= 1
        if let answer { question.found = (question.found ?? []) + answer }
        questions[study] = question
        if question.pending == 0 || best(of: question) != nil { return finish(study) }
        guard answer != nil else { return }
        Task { @MainActor [weak self, grace] in
            try? await Task.sleep(nanoseconds: UInt64(grace * 1_000_000_000))
            self?.finish(study)
        }
    }

    private func best(of question: Question) -> RemoteStudy? {
        guard let found = question.found else { return nil }
        let local = (try? CompareCommand.studies(ofPatient: question.exam, database: context.database())) ?? []
        return RemotePriors.best(for: StudyInfo(question.exam), patient: PatientIdentity(question.exam), found: found, local: local)
    }

    private func finish(_ study: String) {
        guard let question = questions.removeValue(forKey: study) else { return }
        let best = self.best(of: question), isAnswered = question.found != nil
        known[study] = best
        if isAnswered { answered.insert(study) }
        PluginLog.note("exame anterior no PACS: \(!isAnswered ? "sem resposta" : best == nil ? "nada a trazer" : "achado")")
        let answer: Answer = best.map { .found($0) } ?? (isAnswered ? .nothing : .silent)
        question.then.forEach { $0(answer) }
    }

    // MARK: pedidos

    /// O exame anterior foi pedido ao PACS para comparar com `study`.
    func requested(_ prior: RemoteStudy, for study: String) { requested[prior.info.uid] = (study, now()) }

    /// Já foi pedido, e ainda é cedo para pedir de novo.
    func isRequested(_ prior: RemoteStudy) -> Bool {
        requested[prior.info.uid].map { now().timeIntervalSince($0.at) < Self.patience } ?? false
    }

    /// Um exame terminou de chegar. Devolve o exame para o qual ele foi pedido.
    func arrived(_ prior: String) -> String? { requested.removeValue(forKey: prior)?.study }
}
