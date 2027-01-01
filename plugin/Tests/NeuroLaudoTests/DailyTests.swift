import XCTest
import IsiXPluginKit
@testable import NeuroLaudo

/// O dia de laudo: teclas, painel, concluir o exame, técnica e outros pacientes na tela.
final class DailyTests: XCTestCase {
    private typealias Command = NeuroLaudoPlugin.Command

    private func onMain(_ body: @MainActor (Harness) throws -> Void) throws {
        try MainActor.assumeIsolated {
            let h = try Harness()
            h.loadStudies()
            // O IsiX abre só o que se pede: as janelas de cada teste são as que ele abriu.
            h.settings.set(false, forKey: AutoOpen.settingsKey)
            try body(h)
        }
    }

    @MainActor private func open(_ h: Harness, _ series: String...) throws {
        for uid in series { _ = try h.context.stubDatabase.openViewer(forSeries: uid) }
    }

    @MainActor private func viewer(_ h: Harness, _ series: String) throws -> IsiXViewer {
        try XCTUnwrap(h.context.stubViewers.first { $0.stubSeries.seriesInstanceUID == series })
    }

    @MainActor private func onScreen(_ h: Harness) -> [String] { h.context.stubViewers.compactMap(\.stubSeries.seriesInstanceUID) }

    private let all = ["s1-t1", "s1-flair", "s1-dwi", "s1-adc"]

    // MARK: concluir

    func testFinishWarnsOnceAboutSeriesNeverOpened() throws {
        try onMain { h in
        try open(h, "s1-flair", "s1-dwi")
        let front = try viewer(h, "s1-flair")
        let warning = try h.problem(Command.finish, viewer: front)
        XCTAssertTrue(warning.contains("t1_mprage_sag_p2_iso"), warning)
        XCTAssertTrue(warning.contains("ADC"), warning)
        XCTAssertFalse(warning.contains("localizer"), "o localizador não precisa ser aberto")
        XCTAssertEqual(onScreen(h).count, 2, "nada fecha no primeiro X")
        XCTAssertEqual(h.plugin.dayCount?.today, 0)
        // Passou o tempo da confirmação: avisa de novo.
        h.advance(NeuroLaudoPlugin.finishConfirmSeconds + 1)
        _ = try h.problem(Command.finish, viewer: front)
        h.advance(3)
        try h.context.stubRun(Command.finish, viewer: front)
        XCTAssertTrue(onScreen(h).isEmpty)
        XCTAssertEqual(h.plugin.dayCount?.today, 1)
        }
    }

    func testFinishGoesStraightWhenEverythingWasSeen() throws {
        try onMain { h in
        // Todas passaram pela tela, mesmo na mesma janela.
        try open(h, "s1-t1")
        let window = try viewer(h, "s1-t1")
        for uid in all { h.replace(window, series: uid, study: "study-1") }
        try h.context.stubRun(Command.finish, viewer: window)
        XCTAssertEqual(h.presenter.shown.last?.title, "Exame concluído")
        XCTAssertEqual(h.desk.requests.suffix(2), [.close(["study-1"]), .previousApp], "fecha e volta ao programa do laudo")
        }
    }

    /// Num Mac ocupado, N X apertado duas vezes chega com o exame já fechado: o aviso do que foi concluído (e qual é o próximo) fica.
    func testASecondFinishRightAfterTheFirstIsNotAProblem() throws {
        try onMain { h in
        try open(h, "s1-t1", "s1-flair", "s1-dwi", "s1-adc")
        try h.context.stubRun(Command.finish, viewer: try viewer(h, "s1-t1"))
        h.advance(1)
        try h.context.stubRun(Command.finish)
        XCTAssertEqual(h.presenter.shown.last?.title, "Exame concluído")
        h.advance(30)
        _ = try h.problem(Command.finish)
        }
    }

    func testFinishClosesThePriorOfThePatientButNotOtherPatients() throws {
        try onMain { h in
        try open(h, "s1-t1", "s1-flair", "s1-dwi", "s1-adc", "s0-flair", "o-flair")
        try h.context.stubRun(Command.finish, viewer: try viewer(h, "s1-t1"))
        XCTAssertEqual(onScreen(h), ["o-flair"])
        }
    }

    /// Uma cervical do mesmo paciente do exame que se lê, `minutes` depois dele.
    @MainActor private func addCervical(_ h: Harness, minutes: Double) throws {
        let database = h.context.stubDatabase, now = try XCTUnwrap(database.stubStudies.firstIndex { $0.studyInstanceUID == "study-1" })
        let noon = try XCTUnwrap(database.stubStudies[now].studyDate).addingTimeInterval(43_200)
        database.stubStudies[now].studyDescription = "RM ENCEFALO"
        database.stubStudies[now].studyDate = noon
        database.stubStudies.append(IsiXStudy(stubUID: "cervical", patientID: "P1", studyDescription: "RM COLUNA CERVICAL",
                                              studyDate: noon.addingTimeInterval(minutes * 60), modalities: ["MR"]))
        database.stubSeries.append(IsiXSeries(stubUID: "c-t2", studyUID: "cervical", description: "t2_tse_sag", modality: "MR", imageCount: 15))
    }

    /// Crânio e cervical do mesmo dia são dois laudos: concluir um não pode tirar o outro da tela sem laudo.
    func testFinishKeepsTheOtherExamOfTheDay() throws {
        for minutes in [30.0, -30.0] {
            try onMain { h in
            try addCervical(h, minutes: minutes)
            try open(h, "s1-t1", "s1-flair", "s1-dwi", "s1-adc", "s0-flair", "c-t2")
            try h.context.stubRun(Command.finish, viewer: try viewer(h, "s1-t1"))
            XCTAssertEqual(onScreen(h), ["c-t2"], "o anterior fecha, a cervical fica")
            let text = try XCTUnwrap(h.presenter.shown.last?.text)
            XCTAssertTrue(text.contains("Continua na tela: RM COLUNA CERVICAL"), text)
            XCTAssertEqual(h.desk.requests.suffix(3), [.close(["study-1", "study-0"]), .tile, .previousApp], "o que fica ocupa a tela")
            XCTAssertEqual(try state(h, "cervical"), 0)
            // Logo em seguida, outro N X pode ser engano: ela ficaria na lista como ditada, sem laudo.
            let warning = try h.problem(Command.finish, viewer: try viewer(h, "c-t2"))
            XCTAssertTrue(warning.contains("RM COLUNA CERVICAL"), warning)
            XCTAssertEqual(try state(h, "cervical"), 0)
            // Concluída também a cervical, não sobra nada.
            h.advance(60)
            try h.context.stubRun(Command.finish, viewer: try viewer(h, "c-t2"))
            XCTAssertTrue(onScreen(h).isEmpty)
            XCTAssertEqual(h.plugin.dayCount?.today, 2)
            }
        }
    }

    /// Aberta por cima do encéfalo, a cervical mostra só a primeira série; sozinha na tela, é arrumada como qualquer exame.
    func testTheExamThatStaysIsArranged() throws {
        try onMain { h in
        try addCervical(h, minutes: 30)
        for (uid, name) in [("c-t1", "t1_tse_sag"), ("c-stir", "t2_tirm_sag"), ("c-ax", "t2_tse_tra")] {
            h.context.stubDatabase.stubSeries.append(IsiXSeries(stubUID: uid, studyUID: "cervical", description: name, modality: "MR", imageCount: 15))
        }
        try open(h, "s1-t1", "s1-flair", "s1-dwi", "s1-adc")
        h.settings.set(true, forKey: AutoOpen.settingsKey)
        try open(h, "c-t2")
        XCTAssertEqual(onScreen(h).count, 5, "ao lado do que se lê, o IsiX abre só a primeira série")
        try h.context.stubRun(Command.finish, viewer: try viewer(h, "s1-t1"))
        XCTAssertEqual(Set(onScreen(h)), ["c-t2", "c-t1", "c-stir", "c-ax"])
        XCTAssertEqual(h.desk.requests.suffix(3), [.tile, .previousApp, .tile], "o usuário já está no programa do laudo")
        }
    }

    /// O outro exame do dia, já concluído e aberto de novo só para ver, sai junto.
    func testFinishClosesTheOtherExamOfTheDayIfItIsDone() throws {
        try onMain { h in
        try addCervical(h, minutes: 30)
        try open(h, "c-t2")
        try h.context.stubRun(Command.finish, viewer: try viewer(h, "c-t2"))
        try open(h, "s1-t1", "s1-flair", "s1-dwi", "s1-adc", "c-t2")
        try h.context.stubRun(Command.finish, viewer: try viewer(h, "s1-t1"))
        XCTAssertTrue(onScreen(h).isEmpty)
        }
    }

    @MainActor private func state(_ h: Harness, _ study: String) throws -> Int? { try h.context.stubDatabase.study(withInstanceUID: study)?.state }

    /// Na lista do IsiX, a coluna Estado mostra o que já foi concluído.
    func testFinishMarksTheExamAsDictatedInTheList() throws {
        try onMain { h in
        try open(h, "s1-t1", "s1-flair", "s1-dwi", "s1-adc", "s0-flair")
        try h.context.stubRun(Command.finish, viewer: try viewer(h, "s1-t1"))
        XCTAssertEqual(try state(h, "study-1"), 3)
        XCTAssertEqual(try state(h, "study-0"), 0, "o exame anterior não foi laudado agora")
        }
    }

    func testFinishKeepsAStatusFurtherAhead() throws {
        try onMain { h in
        let index = try XCTUnwrap(h.context.stubDatabase.stubStudies.firstIndex { $0.studyInstanceUID == "study-1" })
        h.context.stubDatabase.stubStudies[index].state = 4
        try open(h, all[0], all[1], all[2], all[3])
        try h.context.stubRun(Command.finish, viewer: try viewer(h, "s1-t1"))
        XCTAssertEqual(try state(h, "study-1"), 4, "validado continua validado")
        }
    }

    func testFinishWorksWhenTheListCannotBeWritten() throws {
        try onMain { h in
        h.context.stubDatabase.stubIsReadOnly = true
        try open(h, all[0], all[1], all[2], all[3])
        try h.context.stubRun(Command.finish, viewer: try viewer(h, "s1-t1"))
        XCTAssertEqual(h.presenter.shown.last?.title, "Exame concluído")
        XCTAssertTrue(onScreen(h).isEmpty)
        }
    }

    // MARK: o próximo da lista

    /// A lista do IsiX na ordem da tela: um de outra semana, o exame que se lê, o antigo dele, um já ditado e um por laudar.
    @MainActor private func fillList(_ h: Harness) {
        let date = Date(timeIntervalSince1970: 100 * 86_400)
        var done = IsiXStudy(stubUID: "done", patientID: "P3", studyDescription: "TC FACE", studyDate: date, modalities: ["CT"])
        done.state = 3
        h.context.stubDatabase.stubStudies += [done, IsiXStudy(stubUID: "ct", patientID: "P4", studyDescription: "TC CRANIO",
                                                               studyDate: date, modalities: ["CT"])]
        h.context.stubDatabase.stubSeries += [
            IsiXSeries(stubUID: "ct-relatorio", studyUID: "ct", description: "Dose Report", modality: "SR", number: 1, imageCount: 1),
            IsiXSeries(stubUID: "ct-cranio", studyUID: "ct", description: "Cranio 5.0", modality: "CT", number: 2, imageCount: 30)]
        h.desk.list = ["other", "study-1", "study-0", "done", "ct"]
    }

    @MainActor private func finishFirst(_ h: Harness) throws -> String {
        try open(h, all[0], all[1], all[2], all[3])
        try h.context.stubRun(Command.finish, viewer: try viewer(h, "s1-t1"))
        return try XCTUnwrap(h.presenter.shown.last?.text)
    }

    /// Na linha de baixo costuma estar o exame antigo do mesmo paciente, ou um já ditado: a lista fica no próximo por laudar.
    func testFinishMarksTheNextExamToReportInTheList() throws {
        try onMain { h in
        fillList(h)
        let text = try finishFirst(h)
        XCTAssertEqual(h.desk.requests.suffix(3), [.close(["study-1"]), .select("ct"), .previousApp])
        XCTAssertTrue(text.hasSuffix("No IsiX, Enter abre o próximo: TC CRANIO de 11/04/1970."), text)
        }
    }

    /// Os exames que chegaram acima do que se lia não ficam para trás.
    func testTheNextExamIsLookedForFromTheTopWhenTheListEnds() throws {
        try onMain { h in
        fillList(h)
        h.desk.list = ["other", "ct", "study-0", "done", "study-1"]
        _ = try finishFirst(h)
        XCTAssertEqual(h.desk.requests.suffix(2), [.select("ct"), .previousApp])
        }
    }

    func testNoNextExamWhenTheWholeListIsDone() throws {
        try onMain { h in
        fillList(h)
        h.desk.list = ["other", "study-1", "study-0", "done"]
        let text = try finishFirst(h)
        XCTAssertEqual(h.desk.requests.suffix(2), [.close(["study-1"]), .previousApp])
        XCTAssertFalse(text.contains("próximo"), text)
        }
    }

    /// Com outro exame na tela, o próximo é ele, e a lista não vem para a frente.
    func testNoNextExamWhileAnotherOneIsOnScreen() throws {
        try onMain { h in
        fillList(h)
        try open(h, "o-flair")
        let text = try finishFirst(h)
        XCTAssertFalse(h.desk.requests.contains(.select("ct")))
        XCTAssertFalse(text.contains("próximo"), text)
        }
    }

    // MARK: P, o próximo

    /// Depois de concluir, o mesmo que Enter na lista, sem sair do laudo.
    func testNextOpensTheExamThatFinishMarked() throws {
        try onMain { h in
        fillList(h)
        let index = try XCTUnwrap(h.context.stubDatabase.stubStudies.firstIndex { $0.studyInstanceUID == "ct" })
        h.context.stubDatabase.stubStudies[index].patientName = "FANTOMA^TC"
        _ = try finishFirst(h)
        let copied = h.presenter.copied
        try h.context.stubRun(Command.next)
        XCTAssertEqual(onScreen(h), ["ct-cranio"], "o relatório de dose não é imagem")
        XCTAssertEqual(h.presenter.shown.last?.title, "Próximo exame")
        XCTAssertEqual(h.presenter.shown.last?.text, "FANTOMA^TC · TC CRANIO de 11/04/1970.", "para conferir com o paciente do laudo")
        XCTAssertEqual(h.presenter.copied, copied, "o nome não é copiado")
        }
    }

    /// Pular um exame: ele sai da tela sem ser concluído, e Z volta a ele.
    func testNextLeavesTheExamOnScreenUnfinished() throws {
        try onMain { h in
        fillList(h)
        try open(h, "s1-flair", "s0-flair")
        h.desk.holdsKeys = true
        try h.context.stubRun(Command.next, viewer: try viewer(h, "s1-flair"))
        XCTAssertEqual(h.desk.requests.last, .close(["study-1", "study-0"]))
        XCTAssertEqual(onScreen(h), ["ct-cranio"])
        XCTAssertFalse(h.desk.holdsKeys, "com ⌃⌥ apertadas, o IsiX pediria um intervalo de cortes")
        XCTAssertEqual(try state(h, "study-1"), 0)
        XCTAssertEqual(h.plugin.dayCount?.today, 0)
        XCTAssertEqual(h.presenter.shown.last?.text, "TC CRANIO de 11/04/1970. O que estava na tela ficou por concluir: Z volta a ele.")
        try h.context.stubRun(Command.reopen)
        XCTAssertTrue(onScreen(h).contains("s1-flair"))
        XCTAssertFalse(onScreen(h).contains("ct-cranio"))
        }
    }

    func testNextLeavesTheScreenAsItIsWhenTheListIsDone() throws {
        try onMain { h in
        fillList(h)
        h.desk.list = ["study-1", "study-0", "done"]
        try open(h, "s1-flair")
        XCTAssertTrue(try h.problem(Command.next, viewer: try viewer(h, "s1-flair")).contains("Nenhum outro exame por laudar"))
        XCTAssertEqual(onScreen(h), ["s1-flair"])
        }
    }

    /// Do exame seguinte só veio o relatório de dose: não há o que ler nele.
    func testNextSkipsTheExamWithoutImages() throws {
        try onMain { h in
        fillList(h)
        h.context.stubDatabase.stubStudies.append(IsiXStudy(stubUID: "vazio", patientID: "P5", studyDescription: "TC CRANIO",
                                                            studyDate: Date(timeIntervalSince1970: 100 * 86_400), modalities: ["SR"]))
        h.context.stubDatabase.stubSeries.append(IsiXSeries(stubUID: "vazio-dose", studyUID: "vazio", description: "Dose Report", modality: "SR",
                                                            number: 1, imageCount: 1))
        h.desk.list = ["study-1", "vazio", "ct"]
        try open(h, "s1-flair")
        try h.context.stubRun(Command.next, viewer: try viewer(h, "s1-flair"))
        XCTAssertEqual(onScreen(h), ["ct-cranio"])
        }
    }

    /// O IsiX não abre o exame seguinte: a tela volta a ser a de antes, e P de novo passa ao outro.
    func testNextThatCannotBeOpenedBringsTheScreenBackAndIsSkipped() throws {
        try onMain { h in
        fillList(h)
        h.context.stubDatabase.stubStudies.append(IsiXStudy(stubUID: "ct2", patientID: "P5", studyDescription: "TC FACE",
                                                            studyDate: Date(timeIntervalSince1970: 100 * 86_400), modalities: ["CT"]))
        h.context.stubDatabase.stubSeries.append(IsiXSeries(stubUID: "ct2-face", studyUID: "ct2", description: "Face 1.0", modality: "CT", number: 1,
                                                            imageCount: 90))
        h.desk.list = ["study-1", "ct", "ct2"]
        h.context.stubDatabase.stubUnopenable = ["ct-cranio"]
        try open(h, "s1-flair", "s1-dwi")
        let warning = try h.problem(Command.next, viewer: try viewer(h, "s1-dwi"))
        XCTAssertTrue(warning.contains("TC CRANIO de 11/04/1970"), warning)
        XCTAssertEqual(Set(onScreen(h)), ["s1-flair", "s1-dwi"])
        try h.context.stubRun(Command.next, viewer: try viewer(h, "s1-dwi"))
        XCTAssertEqual(onScreen(h), ["ct2-face"])
        // Chegaram as imagens que faltavam: ele volta a contar.
        h.context.stubDatabase.stubUnopenable = []
        h.desk.list = ["ct2", "ct"]
        h.context.stubEmit(h.arrival([("ct", "ct-cranio")]), kind: .imagesAdded)
        try h.context.stubRun(Command.next, viewer: try viewer(h, "ct2-face"))
        XCTAssertEqual(onScreen(h), ["ct-cranio"])
        }
    }

    /// Com o IsiX recém-aberto não há exame de que partir: vale o primeiro da lista, se não for de outra semana.
    func testNextStartsTheDay() throws {
        try onMain { h in
        fillList(h)
        h.advance(100 * 86_400 - 1_000_000)
        try h.context.stubRun(Command.next)
        XCTAssertEqual(onScreen(h), ["s1-loc"], "o de 1º de abril ficou de outra semana")
        }
    }

    /// Com as teclas valendo no Laudite, não é preciso ir ao IsiX.
    func testFinishTellsTheKeyThatWorksFromTheReport() throws {
        try onMain { h in
        fillList(h)
        h.plugin.toggleOption(NeuroLaudoPlugin.globalKeysOption, window: nil)
        let text = try finishFirst(h)
        XCTAssertTrue(text.hasSuffix("⌃⌥P abre o próximo: TC CRANIO de 11/04/1970."), text)
        }
    }

    func testFinishCopiesOnlySentencesStillNotCopied() throws {
        try onMain { h in
        try open(h, "s1-t1", "s1-flair", "s1-dwi", "s1-adc")
        let front = try viewer(h, "s1-flair")
        h.addLine(front, 40, 200, 160, 200, slice: 0)
        h.addLine(front, 80, 180, 122, 180, slice: 0)
        try h.context.stubRun(Command.evans, viewer: front)
        try h.context.stubRun(Command.reportText, viewer: front)
        let copied = h.presenter.copied.count
        try h.context.stubRun(Command.finish, viewer: front)
        XCTAssertEqual(h.presenter.copied.count, copied, "F já copiou tudo: o que o usuário copiou depois não se perde")

        try open(h, "s1-t1")
        let again = try viewer(h, "s1-t1")
        h.addLine(again, 40, 200, 160, 200, slice: 0)
        h.addLine(again, 80, 180, 122, 180, slice: 0)
        try h.context.stubRun(Command.evans, viewer: again)
        try h.context.stubRun(Command.finish, viewer: again)
        XCTAssertEqual(h.presenter.copied.last, h.plugin.reports.book(for: "study-1")?.text(for: .dfStar))
        XCTAssertEqual(h.plugin.dayCount?.today, 1, "o mesmo exame conta uma vez")
        }
    }

    func testDayCountStartsOverTheNextDay() throws {
        try onMain { h in
        var clock = Date(timeIntervalSince1970: 1_000_000)
        let count = DayCount(store: h.settings, now: { clock })
        count.add()
        count.add()
        XCTAssertEqual(count.today, 2)
        clock = clock.addingTimeInterval(86_400)
        XCTAssertEqual(count.today, 0)
        count.add()
        XCTAssertEqual(count.today, 1)
        }
    }

    // MARK: outros pacientes

    func testJClosesOnlyOtherPatients() throws {
        try onMain { h in
        try open(h, "o-flair", "s0-flair", "s1-flair")
        XCTAssertTrue(h.context.stubPress("j", viewer: try viewer(h, "s1-flair")))
        XCTAssertEqual(onScreen(h), ["s0-flair", "s1-flair"], "o anterior do mesmo paciente fica")
        XCTAssertEqual(h.desk.order.map(\.series), ["s1-flair", "s1-dwi", "s1-adc", "s1-t1"], "cada sequência volta ao lugar dela")
        XCTAssertTrue(h.context.stubPress("j", viewer: try viewer(h, "s1-flair")))
        XCTAssertEqual(h.presenter.shown.last?.text, "Só este paciente está na tela.")
        }
    }

    func testPatientsWithoutIdentificationAreNeverTakenAsTheSame() throws {
        try onMain { h in
        h.context.stubDatabase.stubStudies = [IsiXStudy(stubUID: "study-1", patientID: "", studyDate: nil, modalities: ["MR"]),
                                              IsiXStudy(stubUID: "other", patientID: nil, studyDate: nil, modalities: ["MR"])]
        try open(h, "o-flair", "s1-flair")
        XCTAssertEqual(h.plugin.otherPatients(than: "study-1"), ["other"])
        }
    }

    // MARK: K

    func testKBringsTheRestInSteps() throws {
        try onMain { h in
        try open(h, "s1-flair")
        let front = try viewer(h, "s1-flair")
        XCTAssertTrue(h.context.stubPress("k", viewer: front))
        XCTAssertEqual(Set(onScreen(h)), Set(all))
        XCTAssertTrue(h.context.stubPress("k", viewer: front))
        XCTAssertEqual(h.presenter.shown.last?.text, "Todas as séries deste exame já foram abertas.")
        }
    }

    // MARK: técnica

    func testTechniqueCopiesBothLinesInTheClinicFormat() throws {
        try onMain { h in
        h.context.stubDatabase.stubStudies = h.context.stubDatabase.stubStudies.map {
            IsiXStudy(stubUID: $0.studyInstanceUID, patientID: $0.patientID, studyDescription: "RM ENCEFALO", studyDate: $0.studyDate, modalities: $0.modalities)
        }
        try open(h, "s1-flair")
        let front = try viewer(h, "s1-flair")
        // T sozinho é uma ferramenta do IsiX; depois de N, é a técnica.
        XCTAssertFalse(h.context.stubPress("t", viewer: front))
        XCTAssertTrue(h.context.stubPress("n", viewer: front))
        XCTAssertTrue(h.presenter.keysShown)
        XCTAssertTrue(h.context.stubPress("t", viewer: front))
        XCTAssertFalse(h.presenter.keysShown)
        let star = try XCTUnwrap(h.presenter.copied.last)
        XCTAssertTrue(star.hasPrefix("TÉCNICA:\n\n"), star)
        XCTAssertTrue(star.contains("\n\nEXAMES ANTERIORES:\n\nRessonância magnética do encéfalo do dia "), star)
        try h.context.stubRun(Command.clinicToggle)
        try h.context.stubRun(Command.technique, viewer: front)
        let sabin = try XCTUnwrap(h.presenter.copied.last)
        XCTAssertTrue(sabin.hasPrefix("Técnica: "), sabin)
        XCTAssertTrue(sabin.contains("\nExame comparativo: "), sabin)
        }
    }

    // MARK: teclas

    func testLetterTheUserGaveToIsiXStaysWithIsiX() throws {
        try onMain { h in
        try open(h, "s1-flair")
        h.desk.takenKeys = ["j"]
        XCTAssertFalse(h.context.stubPress("j", viewer: try viewer(h, "s1-flair")))
        XCTAssertTrue(h.context.stubPress("n", viewer: try viewer(h, "s1-flair")))
        XCTAssertTrue(h.context.stubPress("j", viewer: try viewer(h, "s1-flair")), "N J continua valendo")
        }
    }

    func testHeldKeyRunsTheCommandOnce() throws {
        try onMain { h in
        try open(h, "s1-flair")
        let front = try viewer(h, "s1-flair")
        XCTAssertTrue(h.context.stubPress("j", code: 38, viewer: front, at: 10))
        XCTAssertTrue(h.context.stubPress("j", code: 38, viewer: front, at: 10.05), "repetição: não segue para o IsiX")
        XCTAssertTrue(h.context.stubPress("j", code: 38, viewer: front, at: 10.13))
        XCTAssertEqual(h.presenter.shown.count, 1)
        XCTAssertTrue(h.context.stubPress("j", code: 38, viewer: front, at: 11))
        XCTAssertEqual(h.presenter.shown.count, 2)
        // Uma tecla do IsiX que se repete (rolar com a seta) continua toda dele.
        for step in 0..<5 { XCTAssertFalse(h.context.stubPress("", code: 124, viewer: front, at: 12 + Double(step) * 0.03)) }
        }
    }

    func testDigitsOnCTAreAChoice() throws {
        try onMain { h in
        let head = h.addViewer()
        XCTAssertTrue(h.context.stubPress("4", code: 21, viewer: head))
        XCTAssertEqual(head.stubWindowLevel, IsiXWindowLevel(center: 600, width: 2800))
        let brain = h.addViewer(modality: "MR", study: "study-0", series: "rm")
        XCTAssertFalse(h.context.stubPress("4", code: 21, viewer: brain), "na RM os números são do IsiX")
        h.plugin.toggleOption(Command.digitsToggle, window: nil)
        XCTAssertFalse(h.context.stubPress("2", code: 19, viewer: head))
        XCTAssertTrue(h.context.stubPress("2", code: 19, modifiers: [.control, .option], viewer: head), "⌃⌥2 vale sempre")
        }
    }

    // MARK: ASPECTS

    func testAspectsEnterCopiesTheClinicSentence() throws {
        try onMain { h in
        try open(h, "s1-dwi")
        try h.context.stubRun(Command.aspects, viewer: try viewer(h, "s1-dwi"))
        let actions = try XCTUnwrap(h.presenter.aspectsActions), choice = AspectsChoice(affected: ["M1", "C"], side: .left)
        let sentence = "ASPECTS: 8 (território da artéria cerebral média esquerda; acometimento de: C, M1)."
        XCTAssertEqual(actions.sentence(choice), sentence)
        actions.done(choice)
        XCTAssertEqual(h.presenter.copied.last, sentence)
        XCTAssertEqual(h.presenter.shown.last?.text, sentence)
        XCTAssertEqual(h.plugin.reports.book(for: "study-1")?.text(for: .dfStar), sentence)
        // Com outro exame na frente, copia mas avisa que não guardou.
        try open(h, "o-flair")
        actions.done(choice)
        XCTAssertTrue(try XCTUnwrap(h.presenter.shown.last?.text).contains("A janela da frente é de outro exame"))
        }
    }

    /// Os painéis das escalas e do ASPECTS são de um exame: não ficam abertos por cima do próximo paciente.
    func testToolPanelsCloseWithTheirExam() throws {
        try onMain { h in
        try open(h, "s1-flair")
        try h.context.stubRun(Command.scales, viewer: try viewer(h, "s1-flair"))
        try open(h, "s1-dwi")
        XCTAssertEqual(h.presenter.toolsClosed, 0, "outra série do mesmo exame")
        try open(h, "o-flair")
        XCTAssertEqual(h.presenter.toolsClosed, 1, "outro paciente")
        try h.context.stubRun(Command.closeOthers, viewer: try viewer(h, "s1-dwi"))
        try h.context.stubRun(Command.aspects, viewer: try viewer(h, "s1-dwi"))
        for uid in all where !onScreen(h).contains(uid) { try open(h, uid) }
        try h.context.stubRun(Command.finish, viewer: try viewer(h, "s1-dwi"))
        XCTAssertTrue(onScreen(h).isEmpty)
        XCTAssertEqual(h.presenter.toolsClosed, 2, "exame concluído")
        }
    }

    // MARK: painel

    /// As imagens ficam ao lado do painel: a área delas muda quando ele aparece, muda de lugar ou é fechado.
    func testImagesMakeRoomForThePanel() throws {
        try onMain { h in
        let place = CGRect(x: 1588, y: 500, width: 316, height: 500), left = CGRect(x: 16, y: 500, width: 316, height: 500)
        h.presenter.panelFrame = place
        try open(h, "s1-flair")
        XCTAssertNil(h.desk.room, "sem o painel, a tela inteira")
        h.desk.requests = []
        h.plugin.togglePanel()
        XCTAssertEqual(h.desk.room, place)
        XCTAssertEqual(h.desk.requests, [.tile], "as imagens que já estavam abertas saem de baixo dele")
        // O próximo exame já abre ao lado, sem arrumar outra vez.
        h.desk.requests = []
        try open(h, "s1-dwi")
        XCTAssertEqual(h.desk.requests, [])
        // O usuário levou o painel para o outro lado.
        h.presenter.panelFrame = left
        h.presenter.panelActions?.moved()
        XCTAssertEqual(h.desk.room, left)
        XCTAssertEqual(h.desk.requests, [.tile])
        h.presenter.panelActions?.closed()
        XCTAssertNil(h.desk.room, "fechado, as imagens voltam a ocupar a tela")
        XCTAssertEqual(h.desk.requests, [.tile, .tile])
        }
    }

    /// Com o painel ligado, o lugar dele já está guardado antes do primeiro exame, e o IsiX volta ao que era ao sair.
    func testThePlaceOfThePanelWaitsForTheFirstExam() throws {
        try onMain { h in
        h.presenter.panelFrame = CGRect(x: 1588, y: 500, width: 316, height: 500)
        h.settings.set(true, forKey: NeuroLaudoPlugin.panelOpenKey)
        XCTAssertNil(h.desk.room)
        // O IsiX aberto de novo.
        let plugin = NeuroLaudoPlugin()
        plugin.presenter = h.presenter
        plugin.desk = h.desk
        plugin.settings = h.settings
        try plugin.activate(with: IsiXPluginContext())
        XCTAssertEqual(h.desk.room, h.presenter.panelFrame)
        XCTAssertFalse(h.presenter.isPanelVisible, "sem exame, ele não aparece")
        XCTAssertEqual(h.desk.requests, [], "não há o que arrumar")
        plugin.deactivate()
        XCTAssertNil(h.desk.room, "a escolha do usuário volta")
        }
    }

    func testPanelShowsCopiesAndRemovesSentences() throws {
        try onMain { h in
        try open(h, "s1-flair")
        let front = try viewer(h, "s1-flair")
        h.addLine(front, 40, 200, 160, 200, slice: 0)
        h.addLine(front, 80, 180, 122, 180, slice: 0)
        XCTAssertTrue(h.context.stubPress("n", viewer: front))
        XCTAssertTrue(h.context.stubPress("n", viewer: front))
        XCTAssertNotNil(h.presenter.panel)
        try h.context.stubRun(Command.evans, viewer: front)
        let state = h.plugin.panelState()
        XCTAssertEqual(state.lines.map(\.label), ["Técnica", "Exame anterior", "Evans"])
        XCTAssertEqual(state.lines.map(\.isRemovable), [false, false, true])
        XCTAssertEqual(state.unopened, ["t1_mprage_sag_p2_iso", "ep2d_diff_3scan_trace_p2", "ep2d_diff_3scan_trace_p2_ADC"])
        XCTAssertEqual(state.otherPatients, 0)
        let actions = try XCTUnwrap(h.presenter.panelActions), evans = try XCTUnwrap(state.lines.last)
        actions.copyLine(evans.id)
        XCTAssertEqual(h.presenter.copied.last, evans.text)
        actions.removeLine(evans.id)
        XCTAssertEqual(h.plugin.panelState().lines.count, 2)
        }
    }

    func testPanelComesBackIfItWasLeftOpen() throws {
        try onMain { h in
        try open(h, "s1-flair")
        try h.context.stubRun(Command.panel)
        XCTAssertEqual(h.settings.bool(forKey: NeuroLaudoPlugin.panelOpenKey), true)
        h.presenter.hidePanel()     // o IsiX foi fechado com o painel aberto
        try open(h, "s1-dwi")
        XCTAssertNotNil(h.presenter.panel)
        // Fechado pelo botão dele: não volta sozinho.
        h.presenter.panelActions?.closed()
        h.presenter.hidePanel()
        try open(h, "s1-adc")
        XCTAssertNil(h.presenter.panel)
        }
    }

    /// Concluído o exame, o painel sai da frente do laudo e volta com o próximo.
    func testPanelLeavesWithTheLastExamAndReturnsWithTheNext() async throws {
        let h = try await MainActor.run { () -> Harness in
            let h = try Harness()
            h.loadStudies()
            h.settings.set(false, forKey: AutoOpen.settingsKey)
            try open(h, "s1-t1", "s1-flair", "s1-dwi", "s1-adc")
            try h.context.stubRun(Command.panel)
            XCTAssertNotNil(h.presenter.panel)
            try h.context.stubRun(Command.finish, viewer: try viewer(h, "s1-t1"))
            return h
        }
        for _ in 0..<50 where await MainActor.run(body: { h.presenter.panel != nil }) { try await Task.sleep(nanoseconds: 2_000_000) }
        try await MainActor.run {
            XCTAssertNil(h.presenter.panel)
            XCTAssertEqual(h.settings.bool(forKey: NeuroLaudoPlugin.panelOpenKey), true)
            try open(h, "o-flair")
            XCTAssertNotNil(h.presenter.panel)
        }
    }

    func testPanelCountsOtherPatients() throws {
        try onMain { h in
        try open(h, "o-flair", "s1-flair")
        XCTAssertEqual(h.plugin.panelState().otherPatients, 1)
        }
    }
}
