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

    private let context: IsiXPluginContext
    private let now: () -> Date
    /// O exame anterior de cada exame, que só está no PACS.
    private var known: [String: RemoteStudy] = [:]
    /// Exames sobre os quais o PACS já respondeu, e os que esperam resposta.
    private var answered: Set<String> = []
    private(set) var asked: Set<String> = []
    private var waiting: [String: [@MainActor @Sendable (Answer) -> Void]] = [:]
    /// Exames pedidos ao PACS: para comparar com qual, e quando.
    private var requested: [String: (study: String, at: Date)] = [:]
    /// Um pedido sem nenhuma imagem depois deste tempo pode ser repetido.
    static let patience: TimeInterval = 30
    /// A última busca, para os testes esperarem por ela.
    private(set) var task: Task<Void, Never>?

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
        guard waiting[study] == nil else {
            waiting[study]?.append(then)
            return true
        }
        guard let database = try? context.database(), let exam = (try? database.study(withInstanceUID: study)) ?? nil,
              let id = exam.patientID, !id.isEmpty, let network = try? context.network(),
              let servers = try? network.nodes().filter(\.acceptsQuery), !servers.isEmpty else { return false }
        waiting[study] = [then]
        asked.insert(study)
        task = Task { @MainActor [weak self] in
            var found: [RemoteStudy]?
            // Todos ao mesmo tempo: um servidor desligado demora a desistir. O primeiro que tem o exame anterior basta.
            await withTaskGroup(of: [RemoteStudy]?.self) { group in
                for server in servers {
                    group.addTask {
                        let query = IsiXNetworkQuery(level: .study, patientID: id)
                        return (try? await network.find(query, on: server.id))?.compactMap { RemoteStudy($0.values, server: server.name) }
                    }
                }
                for await answer in group {
                    guard let answer else { continue }
                    found = answer
                    if self?.best(for: exam, in: answer) != nil { break }
                }
                group.cancelAll()
            }
            self?.finish(exam, found)
        }
        return true
    }

    private func best(for exam: IsiXStudy, in found: [RemoteStudy]) -> RemoteStudy? {
        let local = (try? CompareCommand.studies(ofPatient: exam, database: context.database())) ?? []
        return RemotePriors.best(for: StudyInfo(exam), patient: PatientIdentity(exam), found: found, local: local)
    }

    private func finish(_ exam: IsiXStudy, _ found: [RemoteStudy]?) {
        let study = exam.studyInstanceUID, best = found.flatMap { self.best(for: exam, in: $0) }
        known[study] = best
        if found != nil { answered.insert(study) }
        PluginLog.note("exame anterior no PACS: \(found == nil ? "sem resposta" : best == nil ? "nada a trazer" : "achado")")
        let answer: Answer = best.map { .found($0) } ?? (found == nil ? .silent : .nothing)
        waiting.removeValue(forKey: study)?.forEach { $0(answer) }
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
