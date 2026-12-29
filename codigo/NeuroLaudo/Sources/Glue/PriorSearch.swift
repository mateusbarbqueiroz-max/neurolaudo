//  NeuroLaudo — procura no PACS o exame anterior que não está neste Mac.
//
//  Pergunta aos servidores da lista do IsiX (Settings › Locations) pelos exames do paciente. Sozinho, só quando o exame acabou de
//  vir do PACS, que então está ao alcance; nos outros casos, quando o usuário pede a comparação (U). Trazer é a pedido, a não ser
//  que o usuário ligue no painel a opção de trazer sozinho.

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
    /// Exames pedidos ao PACS.
    private var requested: [String: Request] = [:]

    struct Request {
        /// O exame com que ele vai ser comparado.
        var study: String
        var at: Date
        /// Ninguém apertou U: ele vem para ficar à mão, sem mudar a tela.
        var isQuiet: Bool
    }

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
        let current = CompareCommand.info(exam, database: database)
        let local = ((try? CompareCommand.studies(ofPatient: exam, database: database)) ?? [])
            .reduce(into: [String: String]()) { $0[$1.uid] = $1.description ?? "" }
        // Todos ao mesmo tempo: o primeiro que tem o exame anterior basta.
        tasks = servers.map { server in
            Task { @MainActor [weak self] in
                let answer = try? await network.find(IsiXNetworkQuery(level: .study, patientID: id), on: server.id)
                var found = answer?.compactMap { RemoteStudy($0.values, server: server.name) }
                if let listed = found { found = await Self.precise(listed, for: current, local: local, on: server, of: network) }
                self?.received(found, for: study)
            }
        }
        return true
    }

    /// Um nome que só lista opções («Coluna cervical ou dorsal ou lombar») não diz se o exame serve: pergunta ao servidor pelas
    /// séries, do exame mais novo ao mais antigo, até achar um da mesma parte. `local`: os nomes dos que já estão neste Mac.
    private static func precise(_ found: [RemoteStudy], for current: StudyInfo, local: [String: String], on server: IsiXDICOMNode,
                                of network: IsiXNetwork) async -> [RemoteStudy] {
        var found = found
        func canServe(_ index: Int) -> Bool { StudyRegion.canMatch(current.description ?? "", found[index].info.description ?? "") }
        let order = found.indices.filter { canServe($0) && (found[$0].info.date ?? .distantFuture) < (current.date ?? .distantPast) }
            .sorted { (found[$0].info.date ?? .distantPast) > (found[$1].info.date ?? .distantPast) }
        for index in order where StudyRegion.offersOptions(found[index].info.description ?? "") {
            let exam = found[index].info
            if let known = local[exam.uid] {
                found[index].info.description = known
            } else {
                guard let answer = try? await network.find(IsiXNetworkQuery(level: .series, studyInstanceUID: exam.uid), on: server.id) else { break }
                let series = answer.map { SeriesInfo(uid: $0["SeriesInstanceUID"] ?? "", description: $0["SeriesDescription"] ?? "",
                                                     modality: $0["Modality"] ?? "", imageCount: 1, seriesNumber: nil) }
                found[index].info.description = StudyRegion.precise(exam.description, series: series)
            }
            if canServe(index) { break }
        }
        return found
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
        guard let database = try? context.database() else { return nil }
        let local = (try? CompareCommand.studies(ofPatient: question.exam, database: database)) ?? []
        return RemotePriors.best(for: CompareCommand.info(question.exam, database: database), patient: PatientIdentity(question.exam),
                                 found: found, local: local)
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
    func requested(_ prior: RemoteStudy, for study: String, isQuiet: Bool) {
        requested[prior.info.uid] = Request(study: study, at: now(), isQuiet: isQuiet)
    }

    /// Vem do PACS sem o usuário ter pedido.
    func isQuiet(_ prior: RemoteStudy) -> Bool { requested[prior.info.uid]?.isQuiet == true }

    /// Já foi pedido, e ainda é cedo para pedir de novo.
    func isRequested(_ prior: RemoteStudy) -> Bool {
        requested[prior.info.uid].map { now().timeIntervalSince($0.at) < Self.patience } ?? false
    }

    /// Um exame terminou de chegar. Devolve o pedido dele, se houve um.
    func arrived(_ prior: String) -> Request? { requested.removeValue(forKey: prior) }
}
