import XCTest
import IsiXPluginKit
@testable import NeuroLaudo

/// O plantão entre um exame e outro: a janela que sobra na tela, o que chega na hora errada e a tecla apertada duas vezes.
final class FlowTests: XCTestCase {
    private typealias Command = NeuroLaudoPlugin.Command

    private func onMain(_ body: @MainActor (Harness) throws -> Void) throws {
        try MainActor.assumeIsolated { try body(try Harness()) }
    }

    @MainActor private func link(_ h: Harness, _ series: String, after seconds: TimeInterval = 2) throws {
        h.advance(seconds)
        for viewer in h.context.stubViewers { h.context.stubClose(viewer) }
        h.advance(1)
        _ = try h.context.stubDatabase.openViewer(forSeries: series)
    }

    @MainActor private func open(_ h: Harness, _ series: String) throws { _ = try h.context.stubDatabase.openViewer(forSeries: series) }

    @MainActor private func onScreen(_ h: Harness) -> Set<String> { Set(h.context.stubViewers.compactMap(\.stubSeries.seriesInstanceUID)) }

    @MainActor private func viewer(_ h: Harness, _ series: String) throws -> IsiXViewer {
        try XCTUnwrap(h.context.stubViewers.first { $0.stubSeries.seriesInstanceUID == series }, series)
    }

    /// O usuário clica em uma janela, que passa para a frente.
    @discardableResult
    @MainActor private func front(_ h: Harness, _ series: String) throws -> IsiXViewer {
        let window = try viewer(h, series)
        h.context.stubViewers.removeAll { $0 === window }
        h.context.stubViewers.append(window)
        return window
    }

    @MainActor private func scroll(_ h: Harness, _ series: String, to slice: Int) throws {
        h.advance(1)
        let window = try front(h, series)
        try window.setCurrentSlice(slice)
        h.context.stubEmit(.sliceChanged(window.id, try window.currentPosition()), kind: .sliceChanged)
    }

    @MainActor private func press(_ h: Harness, _ keys: String) throws {
        for key in keys { XCTAssertTrue(h.context.stubPress(String(key), viewer: try XCTUnwrap(h.context.stubViewers.last))) }
    }

    /// N X na janela da frente.
    @MainActor private func finish(_ h: Harness) throws { try h.context.stubRun(Command.finish, viewer: try XCTUnwrap(h.context.stubViewers.last)) }

    private let sagittal = IsiXImageGeometry(
        columns: 256, rows: 256, columnSpacing: 1, rowSpacing: 1, imagePosition: IsiXVector3(x: -30, y: -128, z: 128),
        rowDirection: IsiXVector3(x: 0, y: 1, z: 0), columnDirection: IsiXVector3(x: 0, y: 0, z: -1), sliceThickness: 4, sliceInterval: 4,
        sliceLocation: 0)

    private let today: Set<String> = ["h-flair", "h-dwi", "h-t1"]

    /// O exame de hoje com a FLAIR ao lado da do ano passado.
    @MainActor private func compare(_ h: Harness) throws {
        h.loadPatients()
        try link(h, "h-loc")
        try front(h, "h-flair")
        try press(h, "u")
        XCTAssertEqual(h.plugin.pairShown?.prior, SeriesPlace(study: "antes", series: "a-flair"))
    }

    // MARK: a janela do anterior que sobra na tela

    func testPriorLeftAloneStillAnswersForTheExamBeingReported() throws {
        try onMain { h in
        try compare(h)
        h.context.stubClose(try viewer(h, "h-flair"))
        XCTAssertNil(h.plugin.pairShown, "sem uma das duas janelas, não há par")
        try front(h, "a-flair")
        try h.context.stubRun(Command.technique, viewer: try viewer(h, "a-flair"))
        XCTAssertTrue(h.presenter.copied.last?.contains("28/10/1970") == true, "o anterior do exame de hoje: \(h.presenter.copied.last ?? "")")
        try finish(h)
        XCTAssertEqual(h.plugin.finished, ["hoje"])
        XCTAssertEqual(onScreen(h), [], "o anterior sai junto")
        }
    }

    func testPriorAnswersForTheExamBeingReportedAfterAnotherSeriesIsOpened() throws {
        try onMain { h in
        try compare(h)
        try open(h, "h-loc")
        XCTAssertNil(h.plugin.pairShown)
        try front(h, "a-flair")
        try finish(h)
        XCTAssertEqual(h.plugin.finished, ["hoje"])
        }
    }

    func testPriorAnswersForTheExamBeingReportedAfterK() throws {
        try onMain { h in
        try compare(h)
        try press(h, "k")
        XCTAssertNil(h.plugin.pairShown)
        try front(h, "a-flair")
        try finish(h)
        XCTAssertEqual(h.plugin.finished, ["hoje"])
        }
    }

    /// Com o exame de hoje fora da tela, o antigo é um exame como outro qualquer.
    func testPriorAnswersForItselfWhenTheExamLeavesTheScreen() throws {
        try onMain { h in
        try compare(h)
        for series in today { h.context.stubClose(try viewer(h, series)) }
        try h.context.stubRun(Command.technique, viewer: try viewer(h, "a-flair"))
        XCTAssertTrue(h.presenter.copied.last?.contains("11/04/1970") == true, "o anterior do antigo: \(h.presenter.copied.last ?? "")")
        }
    }

    /// Depois do U de volta, o exame antigo aberto pela lista responde por si.
    func testRolesEndWithTheComparison() throws {
        try onMain { h in
        try compare(h)
        try press(h, "u")
        XCTAssertEqual(onScreen(h), today)
        try open(h, "a-dwi")
        try h.context.stubRun(Command.technique, viewer: try viewer(h, "a-dwi"))
        XCTAssertTrue(h.presenter.copied.last?.contains("11/04/1970") == true, h.presenter.copied.last ?? "")
        }
    }

    // MARK: o exame concluído que recebe mais imagens

    func testLateSeriesOfAFinishedExamIsToldAndDoesNotReopenIt() throws {
        try onMain { h in
        h.loadPatients()
        try link(h, "h-loc")
        try finish(h)
        XCTAssertEqual(onScreen(h), [])
        h.advance(60)
        h.context.stubDatabase.stubSeries.append(IsiXSeries(stubUID: "h-pos", studyUID: "hoje", description: "AX T1 POS GD", modality: "MR", number: 9, imageCount: 30))
        h.context.stubEmit(h.arrival([("hoje", "h-pos")]), kind: .imagesAdded)
        XCTAssertEqual(onScreen(h), [], "não volta sozinho para a tela")
        XCTAssertEqual(h.presenter.shown.last?.title, "Exame já concluído")
        XCTAssertTrue(h.presenter.shown.last?.text.contains("RM ENCEFALO de 02/12/1971") == true, h.presenter.shown.last?.text ?? "")
        // Também com outro paciente na tela.
        try open(h, "o-loc")
        let count = h.presenter.shown.count
        h.context.stubEmit(h.arrival([("hoje", "h-pos")]), kind: .imagesAdded)
        XCTAssertEqual(h.presenter.shown.count, count + 1)
        XCTAssertEqual(h.presenter.shown.last?.title, "Exame já concluído")
        }
    }

    // MARK: à meia-noite

    /// O encéfalo de 0h10 e a cervical de 23h50 são do mesmo plantão: concluir um não fecha o outro calado.
    func testFinishKeepsTheOtherExamOfTheShiftAcrossMidnight() throws {
        try onMain { h in
        h.loadPatients()
        h.settings.set(false, forKey: AutoOpen.settingsKey)
        let midnight = Calendar.current.startOfDay(for: Date(timeIntervalSince1970: 700 * 86_400))
        for (uid, minutes) in [("hoje", 10.0), ("coluna", -10.0)] {
            let index = try XCTUnwrap(h.context.stubDatabase.stubStudies.firstIndex { $0.studyInstanceUID == uid })
            h.context.stubDatabase.stubStudies[index].studyDate = midnight.addingTimeInterval(minutes * 60)
        }
        for series in ["c-t2", "h-dwi", "h-flair", "h-t1"] { try open(h, series) }
        try finish(h)
        XCTAssertEqual(h.plugin.finished, ["hoje"])
        XCTAssertEqual(onScreen(h), ["c-t2"])
        XCTAssertTrue(h.presenter.shown.last?.text.contains("Continua na tela: RM COLUNA LOMBAR") == true, h.presenter.shown.last?.text ?? "")
        }
    }

    // MARK: fechar o paciente anterior

    /// O exame pesado, aberto antes, termina de carregar depois do que se pediu por último.
    func testClosingThePreviousPatientSparesTheExamOpenedLast() throws {
        try onMain { h in
        h.loadPatients(auto: false)
        h.plugin.toggleOption(NeuroLaudoPlugin.closePreviousOption, window: nil)
        let heavy = h.addViewer(modality: "MR", study: "hoje", series: "h-t1"), last = h.addViewer(modality: "MR", study: "outro", series: "o-flair")
        h.context.stubEmit(.viewerOpened(heavy.id), kind: .viewerOpened)
        XCTAssertTrue(onScreen(h).contains("o-flair"), "é o que se pediu por último, e está na frente")
        h.context.stubEmit(.viewerOpened(last.id), kind: .viewerOpened)
        XCTAssertEqual(onScreen(h), ["o-flair"], "quem fecha é o que se pediu antes")
        }
    }

    // MARK: um exame que não tem o que arrumar

    func testExamWithASingleSeriesTellsOfThePrior() throws {
        try onMain { h in
        h.loadPatients()
        h.context.stubDatabase.stubStudies.append(IsiXStudy(stubUID: "coluna-antes", patientID: "P1", studyDescription: "RM COLUNA LOMBAR",
                                                            studyDate: Date(timeIntervalSince1970: 50 * 86_400), modalities: ["MR"]))
        h.context.stubDatabase.stubSeries.append(IsiXSeries(stubUID: "ca-t2", studyUID: "coluna-antes", description: "t2_tse_sag", modality: "MR",
                                                            number: 1, imageCount: 15))
        h.context.stubDatabase.stubGeometries["c-t2"] = sagittal
        try open(h, "c-t2")
        XCTAssertEqual(h.presenter.shown.last?.text, "Exame anterior de 20/02/1970: U compara.")
        let position = try viewer(h, "c-t2").currentPosition().slice
        XCTAssertEqual(position, 15, "a sagital começa no meio")
        }
    }

    func testTheReportInTheOtherMonitorComesBackOncePerExam() throws {
        try onMain { h in
        for (study, series, count) in [("study-1", "a", 1), ("study-1", "b", 1), ("study-2", "c", 2)] {
            let viewer = h.addViewer(study: study, series: series)
            h.context.stubEmit(.viewerOpened(viewer.id), kind: .viewerOpened)
            // K com a lista de exames à mostra: outra série do mesmo exame não a esconde.
            XCTAssertEqual(h.desk.uncovered, count, "\(study), série \(series)")
        }
        }
    }

    func testKneeIsLeftAtTheFirstSlice() throws {
        try onMain { h in
        h.loadPatients()
        let index = try XCTUnwrap(h.context.stubDatabase.stubStudies.firstIndex { $0.studyInstanceUID == "coluna" })
        h.context.stubDatabase.stubStudies[index].studyDescription = "RM JOELHO DIREITO"
        h.context.stubDatabase.stubGeometries["c-t2"] = sagittal
        try open(h, "c-t2")
        XCTAssertEqual(try viewer(h, "c-t2").currentPosition().slice, 0)
        }
    }

    // MARK: séries que chegam depois

    func testSeriesThatArriveAfterTheArrangementAreTold() throws {
        try onMain { h in
        h.loadPatients()
        try link(h, "h-loc")
        XCTAssertEqual(onScreen(h), today)
        h.advance(60)
        h.context.stubDatabase.stubSeries.append(IsiXSeries(stubUID: "h-pos", studyUID: "hoje", description: "AX T1 POS GD", modality: "MR", number: 9, imageCount: 30))
        h.context.stubEmit(h.arrival([("hoje", "h-pos")]), kind: .imagesAdded)
        XCTAssertEqual(h.presenter.shown.last?.title, "Chegaram mais séries")
        XCTAssertTrue(h.presenter.shown.last?.text.contains("AX T1 POS GD") == true, h.presenter.shown.last?.text ?? "")
        XCTAssertTrue(h.presenter.shown.last?.text.contains("K abre") == true, h.presenter.shown.last?.text ?? "")
        // Mais imagens de uma série que já está na tela não são novidade.
        let count = h.presenter.shown.count
        h.context.stubEmit(h.arrival([("hoje", "h-flair")]), kind: .imagesAdded)
        XCTAssertEqual(h.presenter.shown.count, count)
        }
    }

    func testSeriesThatArriveForAnExamBehindAnotherPatientAreNotToldOverIt() throws {
        try onMain { h in
        h.loadPatients()
        try link(h, "h-loc")
        try open(h, "o-loc")
        h.advance(60)
        h.context.stubDatabase.stubSeries.append(IsiXSeries(stubUID: "h-pos", studyUID: "hoje", description: "AX T1 POS GD", modality: "MR", number: 9, imageCount: 30))
        let count = h.presenter.shown.count
        h.context.stubEmit(h.arrival([("hoje", "h-pos")]), kind: .imagesAdded)
        XCTAssertEqual(h.presenter.shown.count, count)
        }
    }

    // MARK: o exame que volta

    /// O botão do PACS abriu o anterior, K trouxe o exame de volta e abriu uma série a mais: N Z depois traz tudo.
    func testReopenedExamBringsTheSeriesOpenedAfterTheComparison() throws {
        try onMain { h in
        h.loadPatients()
        h.context.stubDatabase.stubSeries.append(IsiXSeries(stubUID: "h-tof", studyUID: "hoje", description: "3D TOF MULTI SLAB", modality: "MR", number: 7, imageCount: 150))
        try link(h, "h-loc")
        XCTAssertEqual(onScreen(h), today)
        try scroll(h, "h-flair", to: 9)
        try scroll(h, "h-dwi", to: 12)
        try link(h, "a-loc")
        XCTAssertEqual(onScreen(h), ["h-dwi", "a-dwi"])
        try press(h, "k")
        XCTAssertTrue(onScreen(h).isSuperset(of: today), "o exame volta inteiro")
        XCTAssertEqual(try viewer(h, "h-flair").currentPosition().slice, 9, "no corte em que estava")
        XCTAssertFalse(onScreen(h).contains("h-tof"), "as outras séries são do K seguinte")
        try front(h, "h-dwi")
        try press(h, "k")
        XCTAssertTrue(onScreen(h).contains("h-tof"))
        try finish(h)
        XCTAssertEqual(onScreen(h), [])
        try h.context.stubRun(Command.reopen)
        XCTAssertEqual(onScreen(h), today.union(["h-tof"]))
        }
    }

    /// O usuário fecha a janela do anterior com a mão: o exame, que voltou só com uma janela, volta inteiro com K.
    func testKBringsTheExamBackAfterThePriorIsClosedByHand() throws {
        try onMain { h in
        h.loadPatients()
        try link(h, "h-loc")
        try scroll(h, "h-flair", to: 9)
        try link(h, "a-loc")
        XCTAssertEqual(onScreen(h), ["h-flair", "a-flair"])
        h.context.stubClose(try viewer(h, "a-flair"))
        XCTAssertNil(h.plugin.pairShown)
        try press(h, "k")
        XCTAssertEqual(onScreen(h), today)
        XCTAssertEqual(try viewer(h, "h-flair").currentPosition().slice, 9)
        }
    }

    // MARK: N X duas vezes

    /// O segundo N X cai no exame que ficou na tela, já visto inteiro: antes de concluí-lo, pergunta.
    func testSecondFinishAsksBeforeConcludingTheExamLeftOnScreen() throws {
        try onMain { h in
        h.loadPatients(auto: false)
        for series in ["o-dwi", "o-flair", "h-dwi", "h-flair", "h-t1"] { try open(h, series) }
        try finish(h)
        XCTAssertEqual(h.plugin.finished, ["hoje"])
        h.advance(1)
        let warning = try h.problem(Command.finish, viewer: try viewer(h, "o-flair"))
        XCTAssertTrue(warning.contains("RM ENCEFALO de 02/12/1971"), warning)
        XCTAssertEqual(h.plugin.finished, ["hoje"])
        XCTAssertEqual(onScreen(h), ["o-dwi", "o-flair"])
        h.advance(2)
        try finish(h)
        XCTAssertEqual(h.plugin.finished, ["hoje", "outro"], "repetido, conclui")
        }
    }

    func testFinishAWhileLaterDoesNotAsk() throws {
        try onMain { h in
        h.loadPatients(auto: false)
        for series in ["o-dwi", "o-flair", "h-dwi", "h-flair", "h-t1"] { try open(h, series) }
        try finish(h)
        h.advance(30)
        try finish(h)
        XCTAssertEqual(h.plugin.finished, ["hoje", "outro"])
        }
    }

    // MARK: teclas

    /// O macOS repete a tecla segurada: o par não abre e fecha sozinho.
    func testHeldKeyRunsTheCommandOnce() throws {
        try onMain { h in
        h.loadPatients()
        try link(h, "h-loc")
        let window = try front(h, "h-flair")
        XCTAssertTrue(h.context.stubPress("u", code: 32, viewer: window, at: 100))
        XCTAssertNotNil(h.plugin.pairShown)
        h.plugin.isRepeatedKey = { true }
        for time in [100.4, 100.5, 100.6] {
            XCTAssertTrue(h.context.stubPress("u", code: 32, viewer: window, at: time), "a tecla continua sendo do complemento")
            XCTAssertNotNil(h.plugin.pairShown)
        }
        h.plugin.isRepeatedKey = { false }
        XCTAssertTrue(h.context.stubPress("u", code: 32, viewer: window, at: 103))
        XCTAssertNil(h.plugin.pairShown)
        // O que não é do complemento continua se repetindo no IsiX.
        XCTAssertFalse(h.context.stubPress("q", code: 12, viewer: try XCTUnwrap(h.context.stubViewers.last), at: 110))
        h.plugin.isRepeatedKey = { true }
        XCTAssertFalse(h.context.stubPress("q", code: 12, viewer: try XCTUnwrap(h.context.stubViewers.last), at: 110.4))
        }
    }

    func testHeldShortcutRunsTheMenuCommandOnce() throws {
        try onMain { h in
        h.loadPatients()
        try link(h, "h-loc")
        h.plugin.isRepeatedKey = { true }
        try h.context.stubRun(Command.comparePrior, viewer: try front(h, "h-flair"))
        XCTAssertNil(h.plugin.pairShown)
        h.plugin.isRepeatedKey = { false }
        try h.context.stubRun(Command.comparePrior, viewer: try front(h, "h-flair"))
        XCTAssertNotNil(h.plugin.pairShown)
        }
    }

    /// Enquanto as séries abrem, o segundo toque fica na fila e chega assim que o comando termina.
    func testSecondPressThatWaitedInTheQueueIsIgnored() throws {
        try MainActor.assumeIsolated {
            let h = try Harness(timing: AutoOpen.Timing(quiet: 0, window: 0.001))
            h.loadPatients(auto: false)
            try link(h, "h-flair")
            let window = try front(h, "h-flair")
            h.plugin.perform(Command.comparePrior, viewer: window, window: nil)
            XCTAssertNotNil(h.plugin.pairShown)
            h.plugin.perform(Command.comparePrior, viewer: window, window: nil)
            XCTAssertNotNil(h.plugin.pairShown, "ninguém viu o par ainda")
            h.advance(0.5)
            h.plugin.perform(Command.comparePrior, viewer: window, window: nil)
            XCTAssertNil(h.plugin.pairShown)
            // Outro comando logo depois não é repetição.
            h.plugin.perform(Command.protocolAuto, viewer: window, window: nil)
            XCTAssertTrue(onScreen(h).isSuperset(of: today))
        }
    }
}
