import XCTest
import IsiXPluginKit
@testable import NeuroLaudo

/// O exame anterior que está no PACS e não neste Mac: U o acha, traz e põe ao lado.
final class PriorSearchTests: XCTestCase {
    private typealias Command = NeuroLaudoPlugin.Command

    // MARK: quem é o paciente

    private func day(_ year: Int, _ month: Int, _ day: Int) -> Date? {
        Calendar.current.date(from: DateComponents(year: year, month: month, day: day))
    }

    func testSameNumberNeedsTheSameBirthOrTheSameName() {
        let maria = PatientIdentity(id: "123", name: "SILVA^MARIA", birthDate: day(1950, 3, 2))
        XCTAssertTrue(maria.isSame(as: PatientIdentity(id: " 123", name: "Maria Silva Souza", birthDate: day(1950, 3, 2))), "nome corrigido")
        XCTAssertTrue(maria.isSame(as: PatientIdentity(id: "123", name: "MARIA SILVA", birthDate: day(1950, 2, 3))), "nascimento digitado errado")
        XCTAssertTrue(maria.isSame(as: PatientIdentity(id: "123")), "sem nada a conferir")
        XCTAssertFalse(maria.isSame(as: PatientIdentity(id: "123", name: "SOUZA^JOAO", birthDate: day(1981, 7, 9))), "outra pessoa, de outra clínica")
        XCTAssertFalse(maria.isSame(as: PatientIdentity(id: "123", name: "SOUZA^JOAO")))
        XCTAssertFalse(maria.isSame(as: PatientIdentity(id: "124", name: "SILVA^MARIA", birthDate: day(1950, 3, 2))))
        XCTAssertFalse(PatientIdentity(id: "").isSame(as: PatientIdentity(id: "")))
    }

    // MARK: o que o PACS responde

    private func answer(_ uid: String, _ date: String, _ name: String = "RM ENCEFALO", _ modality: String = "MR", patient: String = "TESTE^ANA",
                        birth: String = "19500302") -> [String: String] {
        ["StudyInstanceUID": uid, "PatientID": "P1", "PatientName": patient, "PatientBirthDate": birth, "StudyDate": date, "StudyTime": "101530.00",
         "StudyDescription": name, "ModalitiesInStudy": modality]
    }

    func testAnswerIsReadAsAnExam() throws {
        let study = try XCTUnwrap(RemoteStudy(answer("1.2", "20260110", "RM ENCEFALO", "MR\\SR"), server: "PACS"))
        XCTAssertEqual(study.info.uid, "1.2")
        XCTAssertEqual(study.info.modalities, ["MR", "SR"])
        XCTAssertEqual(study.info.date, Calendar.current.date(from: DateComponents(year: 2026, month: 1, day: 10, hour: 10, minute: 15, second: 30)))
        XCTAssertEqual(study.patient, PatientIdentity(id: "P1", name: "TESTE^ANA", birthDate: study.patient.birthDate))
        XCTAssertTrue(Calendar.current.isDate(try XCTUnwrap(study.patient.birthDate), inSameDayAs: try XCTUnwrap(day(1950, 3, 2))))
        XCTAssertNil(RemoteStudy(["PatientID": "P1"], server: "PACS"), "sem o identificador do exame não dá para pedir")
        // Servidor que não diz a modalidade: o nome do exame diz.
        XCTAssertEqual(RemoteStudy(answer("1", "20260110", "TC DE CRANIO", ""), server: "")?.info.modalities, ["CT"])
        XCTAssertEqual(RemoteStudy(answer("1", "2026.01.10", "RESSONANCIA MAGNETICA DO CRANIO", ""), server: "")?.info.modalities, ["MR"])
    }

    func testTheMostRecentComparableExamIsTheOneToBring() throws {
        let current = StudyInfo(uid: "hoje", date: day(2026, 12, 29), modalities: ["MR"], description: "RM ENCEFALO")
        let ana = PatientIdentity(id: "P1", name: "TESTE^ANA", birthDate: day(1950, 3, 2))
        let found = try [answer("hoje", "20261229"), answer("velho", "20200110"), answer("novo", "20260110"), answer("depois", "20261230"),
                         answer("coluna", "20261001", "RM COLUNA LOMBAR"), answer("tc", "20261101", "TC DE CRANIO", "CT"),
                         answer("outra", "20261201", patient: "SOUZA^JOAO", birth: "19810709")]
            .map { try XCTUnwrap(RemoteStudy($0, server: "PACS")) }
        XCTAssertEqual(RemotePriors.best(for: current, patient: ana, found: found, local: [])?.info.uid, "novo")
        // O que está neste Mac é igual ou mais novo: nada a trazer.
        let here = StudyInfo(uid: "novo", date: day(2026, 1, 10), modalities: ["MR"], description: "RM ENCEFALO")
        XCTAssertNil(RemotePriors.best(for: current, patient: ana, found: found, local: [here]))
        let old = StudyInfo(uid: "velho", date: day(2020, 1, 10), modalities: ["MR"], description: "RM ENCEFALO")
        XCTAssertEqual(RemotePriors.best(for: current, patient: ana, found: found, local: [old])?.info.uid, "novo", "o do PACS é mais novo")
    }

    func testLinkAsksOnlyForTheExam() {
        XCTAssertEqual(RetrieveLink.url(study: "1.2.3", server: "PACS São João & Cia+1")?.absoluteString,
                       "isix://?methodName=Retrieve&retrieveOnlyIfNeeded=yes&serverName=PACS%20S%C3%A3o%20Jo%C3%A3o%20%26%20Cia%2B1"
                       + "&filterKey=StudyInstanceUID&filterValue=1.2.3")
    }

    // MARK: U

    /// Neste Mac, só o exame de hoje (e, com `old`, um bem antigo); no PACS, também o do ano passado.
    @MainActor private func load(_ h: Harness, old: Bool = false, answers: Bool = true, server: Bool = true, auto: Bool = true) {
        let birth = day(1950, 3, 2)
        func study(_ uid: String, _ when: Double) -> IsiXStudy {
            IsiXStudy(stubUID: uid, patientID: "P1", name: "TESTE^ANA", birthDate: birth, studyDescription: "RM ENCEFALO",
                      studyDate: Date(timeIntervalSince1970: when * 86_400), modalities: ["MR"])
        }
        h.context.stubDatabase.stubStudies = [study("hoje", 700)] + (old ? [study("antigo", 100)] : [])
        h.context.stubDatabase.stubSeries = series("hoje", "h") + (old ? series("antigo", "v") : [])
        h.settings.set(auto, forKey: AutoOpen.settingsKey)
        if server {
            h.context.stubNetwork.stubAdd(IsiXDICOMNode(stubName: "PACS"), answer: answers
                ? [answer("hoje", "19711202"), answer("antes", "19701028"), answer("antigo", "19700411")].map { IsiXQueryMatch(stubValues: $0) } : nil)
        }
        h.context.stubNetwork.stubAdd(IsiXDICOMNode(stubName: "Só envio", acceptsQuery: false), answer: [])
        h.desk.onSwap = { [weak h] place, series in
            guard let h, let viewer = h.context.stubViewers.first(where: { $0.stubSeries.seriesInstanceUID == place.series }) else { return false }
            h.replace(viewer, series: series, study: place.study)
            return true
        }
    }

    private func series(_ study: String, _ code: String) -> [IsiXSeries] {
        [("loc", "localizer"), ("dwi", "ep2d_diff_TRACEW"), ("flair", "Ax T2 FLAIR")].enumerated().map { number, item in
            IsiXSeries(stubUID: "\(code)-\(item.0)", studyUID: study, description: item.1, modality: "MR", number: number + 1, imageCount: 30)
        }
    }

    /// O exame do ano passado chega inteiro.
    @MainActor private func arrive(_ h: Harness) {
        h.advance(20)
        h.context.stubDatabase.stubStudies.append(IsiXStudy(stubUID: "antes", patientID: "P1", name: "TESTE^ANA", birthDate: day(1950, 3, 2),
            studyDescription: "RM ENCEFALO", studyDate: Date(timeIntervalSince1970: 300 * 86_400), modalities: ["MR"]))
        h.context.stubDatabase.stubSeries += series("antes", "a")
        h.context.stubEmit(h.arrival([("antes", "a-flair")]), kind: .imagesAdded)
    }

    @MainActor private func onScreen(_ h: Harness) -> Set<String> { Set(h.context.stubViewers.compactMap(\.stubSeries.seriesInstanceUID)) }

    /// Faz `body` e espera a resposta do PACS.
    private func ask(_ h: Harness, _ body: @escaping @MainActor @Sendable (Harness) throws -> Void) async throws {
        try await MainActor.run { try body(h) }
        for task in await MainActor.run(body: { h.plugin.priors?.tasks ?? [] }) { await task.value }
    }

    func testUBringsThePriorFromThePACSAndPairsWhenItArrives() async throws {
        let h = try await MainActor.run { () -> Harness in
            let h = try Harness()
            load(h)
            _ = try h.context.stubDatabase.openViewer(forSeries: "h-loc")
            return h
        }
        try await ask(h) { XCTAssertTrue($0.context.stubPress("u")) }
        try await MainActor.run {
            XCTAssertEqual(h.context.stubNetwork.stubQueries.map(\.node), ["no-PACS"])
            XCTAssertEqual(h.context.stubNetwork.stubQueries.first?.query.patientID, "P1")
            XCTAssertEqual(h.desk.requests.last, .retrieve("antes", "PACS"))
            XCTAssertEqual(h.presenter.shown.last?.title, "Buscando o exame anterior")
            XCTAssertTrue(h.presenter.shown.last?.text.contains("de 28/10/1970") == true, h.presenter.shown.last?.text ?? "")
            // Enquanto ele não chega, a leitura segue, e U de novo não o pede outra vez.
            XCTAssertTrue(try h.problem(Command.comparePrior).contains("ainda está chegando"))
            XCTAssertEqual(h.desk.requests.filter { $0 == .retrieve("antes", "PACS") }.count, 1)
            let reading = try XCTUnwrap(h.context.stubViewers.first { $0.stubSeries.seriesInstanceUID == "h-flair" })
            h.context.stubViewers.removeAll { $0 === reading }
            h.context.stubViewers.append(reading)
            arrive(h)
            XCTAssertEqual(h.plugin.pairShown?.current, SeriesPlace(study: "hoje", series: "h-flair"), "a série que se lê quando ele chega")
            XCTAssertEqual(h.plugin.pairShown?.prior, SeriesPlace(study: "antes", series: "a-flair"))
            XCTAssertFalse(h.plugin.priors?.asked.contains("antes") == true, "o anterior chegou para comparar: ninguém procura o anterior dele")
            XCTAssertTrue(h.context.stubPress("u"))
            XCTAssertEqual(onScreen(h), ["h-flair", "h-dwi"])
        }
    }

    /// Com o nome da tabela TUSS, o nome do exame no PACS não diz o nível da coluna: o complemento pergunta pelas séries dele, do
    /// mais novo ao mais antigo, até achar um do mesmo nível.
    func testLevelOfTheSpineIsAskedToThePACS() async throws {
        let spine = "RM - Coluna cervical ou dorsal ou lombar"
        let h = try await MainActor.run { () -> Harness in
            let h = try Harness()
            load(h, server: false, auto: false)
            h.context.stubDatabase.stubStudies[0].studyDescription = spine
            for index in h.context.stubDatabase.stubSeries.indices { h.context.stubDatabase.stubSeries[index].seriesDescription = "t2_tse_sag_lombar" }
            let studies = [answer("hoje", "19711202", spine), answer("lombar-1", "19700105", spine), answer("cervical", "19710801", spine),
                           answer("lombar-2", "19701028", spine), answer("cranio", "19711001", "RM - Crânio (encéfalo)")]
            let series = [("cervical", "SAG T2 CERVICAL"), ("lombar-2", "SAG T2 LOMBAR"), ("lombar-1", "SAG T2 LOMBAR")].map {
                IsiXQueryMatch(stubValues: ["StudyInstanceUID": $0.0, "SeriesDescription": $0.1, "Modality": "MR"], level: .series)
            }
            h.context.stubNetwork.stubAdd(IsiXDICOMNode(stubName: "PACS"), answer: studies.map { IsiXQueryMatch(stubValues: $0) } + series)
            _ = try h.context.stubDatabase.openViewer(forSeries: "h-dwi")
            return h
        }
        try await ask(h) { XCTAssertTrue($0.context.stubPress("u")) }
        await MainActor.run {
            XCTAssertEqual(h.desk.requests.last, .retrieve("lombar-2", "PACS"))
            XCTAssertEqual(h.context.stubNetwork.stubQueries.map(\.query.studyInstanceUID), [nil, "cervical", "lombar-2"],
                           "só pergunta pelos que podem servir, e só até achar")
        }
    }

    /// O exame veio do PACS agora: o complemento já pergunta pelo anterior, e o aviso diz o que há.
    func testExamThatCameFromThePACSTellsOfANewerPriorThere() async throws {
        let h = try await MainActor.run { () -> Harness in
            let h = try Harness()
            load(h, old: true)
            return h
        }
        try await ask(h) { h in
            h.context.stubEmit(h.arrival([("hoje", "h-loc")]), kind: .imagesAdded)
        }
        try await MainActor.run {
            XCTAssertEqual(h.context.stubNetwork.stubQueries.count, 1)
            XCTAssertEqual(h.presenter.shown.last?.text, "Exame anterior de 28/10/1970 no PACS: U traz e compara.\nNão encontrei: ADC, SWI ou T2*, T2, T1.",
                           "um aviso só, com o que falta no exame")
            XCTAssertEqual(h.desk.requests.filter { $0 == .retrieve("antes", "PACS") }, [], "sem U, nada é trazido")
            XCTAssertEqual(h.plugin.panelState().lines.last?.warning, "No PACS há um de 28/10/1970: U traz.")
            try h.context.stubRun(Command.technique)
            XCTAssertTrue(h.presenter.shown.last?.text.contains("No PACS há um exame anterior mais recente, de 28/10/1970") == true,
                          h.presenter.shown.last?.text ?? "")
            XCTAssertTrue(h.context.stubPress("u"))
            XCTAssertEqual(h.desk.requests.last, .retrieve("antes", "PACS"))
            // Com pressa, U de novo compara com o que já está neste Mac.
            XCTAssertTrue(h.context.stubPress("u"))
            XCTAssertEqual(h.plugin.pairShown?.prior.study, "antigo")
            arrive(h)
            XCTAssertEqual(h.plugin.pairShown?.prior.study, "antigo", "não troca o par que se está vendo")
            XCTAssertEqual(h.presenter.shown.last?.title, "Chegou o exame anterior")
            XCTAssertNil(h.plugin.panelState().lines.last?.warning)
            // U volta, e U de novo compara com o que chegou.
            for _ in 0..<2 { XCTAssertTrue(h.context.stubPress("u")) }
            XCTAssertEqual(h.plugin.pairShown?.prior.study, "antes")
        }
    }

    /// Com a opção ligada, o exame anterior vem sem U e fica à mão: a tela não muda até o usuário pedir.
    func testPriorComesByItselfWithTheOptionOn() async throws {
        let h = try await MainActor.run { () -> Harness in
            let h = try Harness()
            load(h)
            XCTAssertEqual(h.plugin.panelState().options.first { $0.id == NeuroLaudoPlugin.fetchPriorOption }?.isOn, false, "vem desligada")
            h.plugin.toggleOption(NeuroLaudoPlugin.fetchPriorOption, window: nil)
            return h
        }
        try await ask(h) { h in h.context.stubEmit(h.arrival([("hoje", "h-loc")]), kind: .imagesAdded) }
        try await MainActor.run {
            XCTAssertEqual(h.desk.requests.filter { $0 == .retrieve("antes", "PACS") }.count, 1)
            XCTAssertTrue(h.presenter.shown.last?.text.contains("de 28/10/1970 vindo do PACS") == true, h.presenter.shown.last?.text ?? "")
            arrive(h)
            XCTAssertNil(h.plugin.pairShown, "ninguém apertou U")
            XCTAssertEqual(h.presenter.shown.last?.title, "Chegou o exame anterior")
            XCTAssertTrue(h.context.stubPress("u"))
            XCTAssertEqual(h.plugin.pairShown?.prior.study, "antes")
        }
    }

    /// U enquanto ele ainda vem sozinho: não pede outra vez, e ele entra ao lado quando chegar.
    func testUWhileThePriorComesByItself() async throws {
        let h = try await MainActor.run { () -> Harness in
            let h = try Harness()
            load(h)
            h.settings.set(true, forKey: NeuroLaudoPlugin.fetchPriorKey)
            return h
        }
        // Vale também para o exame aberto pela lista, que já estava neste Mac.
        try await ask(h) { h in _ = try h.context.stubDatabase.openViewer(forSeries: "h-loc") }
        try await MainActor.run {
            XCTAssertEqual(h.desk.requests.filter { $0 == .retrieve("antes", "PACS") }.count, 1)
            XCTAssertTrue(h.context.stubPress("u"))
            XCTAssertEqual(h.presenter.shown.last?.title, "Buscando o exame anterior")
            XCTAssertEqual(h.desk.requests.filter { $0 == .retrieve("antes", "PACS") }.count, 1)
            arrive(h)
            XCTAssertEqual(h.plugin.pairShown?.prior.study, "antes")
        }
    }

    /// Pedido há mais tempo do que a paciência, mas ainda chegando: U não pede de novo.
    func testSlowPriorIsNotAskedTwice() async throws {
        let h = try await MainActor.run { () -> Harness in
            let h = try Harness()
            load(h)
            _ = try h.context.stubDatabase.openViewer(forSeries: "h-loc")
            return h
        }
        try await ask(h) { XCTAssertTrue($0.context.stubPress("u")) }
        try await MainActor.run {
            h.advance(PriorSearch.patience + 5)
            h.context.stubEmit(h.arrival([("antes", "a-loc")], complete: false), kind: .imagesAdded)
            XCTAssertTrue(try h.problem(Command.comparePrior).contains("ainda está chegando"))
            XCTAssertEqual(h.desk.requests.filter { $0 == .retrieve("antes", "PACS") }.count, 1)
        }
    }

    /// Várias séries abrindo ao mesmo tempo, e um servidor mudo: uma pergunta só.
    func testTheAutomaticQuestionIsAskedOnce() async throws {
        let h = try await MainActor.run { () -> Harness in
            let h = try Harness()
            load(h, answers: false)
            return h
        }
        try await ask(h) { h in h.context.stubEmit(h.arrival([("hoje", "h-loc")]), kind: .imagesAdded) }
        try await ask(h) { h in
            for viewer in h.context.stubViewers { h.context.stubClose(viewer) }
            _ = try h.context.stubDatabase.openViewer(forSeries: "h-loc")
        }
        await MainActor.run {
            XCTAssertEqual(h.context.stubNetwork.stubQueries.count, 1)
            XCTAssertFalse(h.presenter.shown.contains { $0.text.contains("PACS") }, "o servidor mudo não vira aviso")
        }
    }

    func testNothingInThePACSIsSaid() async throws {
        let h = try await MainActor.run { () -> Harness in
            let h = try Harness()
            load(h, server: false)
            h.context.stubNetwork.stubAdd(IsiXDICOMNode(stubName: "PACS"), answer: [
                IsiXQueryMatch(stubValues: answer("hoje", "19711202")),
                IsiXQueryMatch(stubValues: answer("de-outro", "19701028", patient: "SOUZA^JOAO", birth: "19810709"))])
            _ = try h.context.stubDatabase.openViewer(forSeries: "h-loc")
            return h
        }
        try await ask(h) { XCTAssertTrue($0.context.stubPress("u")) }
        try await MainActor.run {
            XCTAssertEqual(h.presenter.shown.last?.style, .problem)
            XCTAssertTrue(h.presenter.shown.last?.text.contains("nem neste Mac nem no PACS") == true, h.presenter.shown.last?.text ?? "")
            try h.context.stubRun(Command.technique)
            XCTAssertTrue(h.presenter.shown.last?.text.contains("procurado neste Mac e no PACS") == true, h.presenter.shown.last?.text ?? "")
        }
    }

    /// Outro paciente, aberto enquanto o PACS não respondia.
    @MainActor private func openOther(_ h: Harness) throws {
        h.context.stubDatabase.stubStudies.append(IsiXStudy(stubUID: "outro", patientID: "P2", studyDescription: "RM ENCEFALO",
                                                            studyDate: Date(timeIntervalSince1970: 700 * 86_400), modalities: ["MR"]))
        h.context.stubDatabase.stubSeries += series("outro", "o")
        _ = try h.context.stubDatabase.openViewer(forSeries: "o-loc")
    }

    /// «Não há exame anterior deste paciente» sobre a imagem de outro é um engano à espera de acontecer.
    func testAnswerAboutAnotherPatientIsNotShownOverTheOneInFront() async throws {
        let h = try await MainActor.run { () -> Harness in
            let h = try Harness()
            load(h, server: false, auto: false)
            h.context.stubNetwork.stubAdd(IsiXDICOMNode(stubName: "PACS"), answer: [])
            _ = try h.context.stubDatabase.openViewer(forSeries: "h-flair")
            return h
        }
        try await ask(h) { h in
            XCTAssertTrue(h.context.stubPress("u"))
            try self.openOther(h)
        }
        await MainActor.run {
            XCTAssertFalse(h.presenter.shown.contains { $0.text.contains("Não há exame anterior") }, h.presenter.shown.last?.text ?? "")
        }
    }

    /// O exame achado é trazido do mesmo jeito, sem aviso sobre o outro paciente.
    func testPriorFoundWithAnotherPatientInFrontIsBroughtQuietly() async throws {
        let h = try await MainActor.run { () -> Harness in
            let h = try Harness()
            load(h, auto: false)
            _ = try h.context.stubDatabase.openViewer(forSeries: "h-flair")
            return h
        }
        try await ask(h) { h in
            XCTAssertTrue(h.context.stubPress("u"))
            try self.openOther(h)
        }
        await MainActor.run {
            XCTAssertEqual(h.desk.requests.last, .retrieve("antes", "PACS"))
            XCTAssertFalse(h.presenter.shown.contains { $0.title == "Buscando o exame anterior" })
        }
    }

    /// U antes da resposta compara com o que já estava neste Mac; a resposta diz que há um mais recente.
    func testAnswerThatComesAfterUTellsOfTheNewerPrior() async throws {
        let h = try await MainActor.run { () -> Harness in
            let h = try Harness()
            load(h, old: true)
            return h
        }
        try await ask(h) { h in
            h.context.stubEmit(h.arrival([("hoje", "h-loc")]), kind: .imagesAdded)
            XCTAssertTrue(h.context.stubPress("u"))
            XCTAssertEqual(h.plugin.pairShown?.prior.study, "antigo")
        }
        try await MainActor.run {
            let text = h.presenter.shown.first { $0.text.contains("mais recente") }?.text
            XCTAssertEqual(text, "Há um mais recente no PACS, de 28/10/1970. U volta ao exame inteiro, e U de novo o traz.")
            XCTAssertEqual(h.desk.requests.filter { $0 == .retrieve("antes", "PACS") }, [])
            XCTAssertTrue(h.context.stubPress("u"))
            XCTAssertNil(h.plugin.pairShown)
            XCTAssertTrue(h.context.stubPress("u"))
            XCTAssertEqual(h.desk.requests.last, .retrieve("antes", "PACS"))
        }
    }

    func testPACSThatDoesNotAnswerIsSaid() async throws {
        let h = try await MainActor.run { () -> Harness in
            let h = try Harness()
            load(h, answers: false)
            _ = try h.context.stubDatabase.openViewer(forSeries: "h-loc")
            return h
        }
        for _ in 0..<2 { try await ask(h) { XCTAssertTrue($0.context.stubPress("u")) } }
        try await MainActor.run {
            XCTAssertTrue(h.presenter.shown.last?.text.contains("o PACS não respondeu") == true, h.presenter.shown.last?.text ?? "")
            XCTAssertEqual(h.context.stubNetwork.stubQueries.count, 2, "U de novo tenta de novo")
            try h.context.stubRun(Command.technique)
            XCTAssertTrue(h.presenter.shown.last?.text.contains("só neste Mac, não no PACS") == true, h.presenter.shown.last?.text ?? "")
        }
    }

    /// Um servidor desligado demora a desistir: não atrasa a resposta de quem tem o exame.
    func testServerThatIsOffDoesNotHoldTheAnswer() async throws {
        let h = try await MainActor.run { () -> Harness in
            let h = try Harness()
            h.context.stubNetwork.stubAdd(IsiXDICOMNode(stubName: "Desligado"), answer: nil, seconds: 3)
            load(h)
            _ = try h.context.stubDatabase.openViewer(forSeries: "h-loc")
            XCTAssertTrue(h.context.stubPress("u"))
            return h
        }
        for _ in 0..<50 where await MainActor.run(body: { h.desk.requests.last != .retrieve("antes", "PACS") }) {
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        await MainActor.run { XCTAssertEqual(h.desk.requests.last, .retrieve("antes", "PACS")) }
    }

    /// Quem respondeu não tem exame anterior, e o outro servidor está mudo: a espera tem limite.
    func testOneAnswerIsEnoughAfterAWhile() async throws {
        let h = try await MainActor.run { () -> Harness in
            let h = try Harness()
            load(h, server: false)
            h.context.stubNetwork.stubAdd(IsiXDICOMNode(stubName: "Desligado"), answer: nil, seconds: 3)
            h.context.stubNetwork.stubAdd(IsiXDICOMNode(stubName: "PACS"), answer: [IsiXQueryMatch(stubValues: answer("hoje", "19711202"))])
            h.plugin.priors?.grace = 0.05
            _ = try h.context.stubDatabase.openViewer(forSeries: "h-loc")
            XCTAssertTrue(h.context.stubPress("u"))
            return h
        }
        for _ in 0..<50 where await MainActor.run(body: { h.presenter.shown.last?.style != .problem }) { try await Task.sleep(nanoseconds: 10_000_000) }
        await MainActor.run { XCTAssertEqual(h.presenter.shown.last?.text, NeuroLaudoPlugin.noPriorAnywhere) }
    }

    func testWithoutAServerToAskUSaysWhatToDo() throws {
        try MainActor.assumeIsolated {
            let h = try Harness()
            load(h, server: false)
            _ = try h.context.stubDatabase.openViewer(forSeries: "h-loc")
            XCTAssertTrue(try h.problem(Command.comparePrior).contains("Traga o exame anterior do PACS"))
            XCTAssertEqual(h.plugin.priors?.tasks.count, 0)
        }
    }

    /// Exame concluído antes de o anterior chegar: nada abre sozinho.
    func testPriorThatArrivesAfterTheExamLeftStaysInTheList() async throws {
        let h = try await MainActor.run { () -> Harness in
            let h = try Harness()
            load(h)
            _ = try h.context.stubDatabase.openViewer(forSeries: "h-loc")
            return h
        }
        try await ask(h) { XCTAssertTrue($0.context.stubPress("u")) }
        try await MainActor.run {
            for viewer in h.context.stubViewers { h.context.stubClose(viewer) }
            arrive(h)
            XCTAssertEqual(onScreen(h), [])
        }
    }

    /// Um exame aberto da lista, sem ter vindo do PACS agora: só U pergunta.
    func testExamFromTheListAsksNothingByItself() async throws {
        let h = try await MainActor.run { () -> Harness in
            let h = try Harness()
            load(h)
            return h
        }
        try await ask(h) { _ = try $0.context.stubDatabase.openViewer(forSeries: "h-loc") }
        await MainActor.run { XCTAssertEqual(h.context.stubNetwork.stubQueries.count, 0) }
    }

    // MARK: o mesmo número em duas clínicas

    func testExamOfAnotherPersonWithTheSameNumberIsNeverThePrior() throws {
        try MainActor.assumeIsolated {
            let h = try Harness()
            load(h, server: false)
            h.context.stubDatabase.stubStudies.append(IsiXStudy(stubUID: "alheio", patientID: "P1", name: "SOUZA^JOAO", birthDate: day(1981, 7, 9),
                studyDescription: "RM ENCEFALO", studyDate: Date(timeIntervalSince1970: 300 * 86_400), modalities: ["MR"]))
            h.context.stubDatabase.stubSeries += series("alheio", "x")
            _ = try h.context.stubDatabase.openViewer(forSeries: "h-loc")
            XCTAssertTrue(try h.problem(Command.comparePrior).contains("Não há exame anterior"))
            try h.context.stubRun(Command.technique)
            XCTAssertFalse(h.presenter.shown.last?.text.contains("28/10/1970") == true, h.presenter.shown.last?.text ?? "")
            _ = try h.context.stubDatabase.openViewer(forSeries: "x-flair")
            XCTAssertEqual(h.plugin.otherPatients(than: "hoje"), ["alheio"])
        }
    }
}
