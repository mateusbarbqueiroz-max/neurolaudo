import XCTest
import IsiXPluginKit
@testable import NeuroLaudo

/// O link do PACS fecha o exame que se lia: o anterior entra ao lado dele, e N Z traz de volta o que saiu da tela.
final class ReturnTests: XCTestCase {
    private typealias Command = NeuroLaudoPlugin.Command

    private func onMain(_ body: @MainActor (Harness) throws -> Void) throws {
        try MainActor.assumeIsolated { try body(try Harness()) }
    }

    /// Três exames de um paciente (hoje, o do ano passado e um mais antigo) e um de outro paciente.
    @MainActor private func load(_ h: Harness, auto: Bool = true) {
        func study(_ uid: String, _ patient: String, _ day: Double, _ name: String = "RM ENCEFALO", _ modality: String = "MR") -> IsiXStudy {
            IsiXStudy(stubUID: uid, patientID: patient, studyDescription: name, studyDate: Date(timeIntervalSince1970: day * 86_400), modalities: [modality])
        }
        h.context.stubDatabase.stubStudies = [
            study("hoje", "P1", 700), study("antes", "P1", 300), study("antigo", "P1", 100), study("coluna", "P1", 200, "RM COLUNA LOMBAR"),
            study("outro", "P2", 700),
        ]
        func series(_ uid: String, _ study: String, _ name: String, _ number: Int) -> IsiXSeries {
            IsiXSeries(stubUID: uid, studyUID: study, description: name, modality: "MR", number: number, imageCount: 30)
        }
        h.context.stubDatabase.stubSeries = [("h", "hoje"), ("a", "antes"), ("v", "antigo"), ("o", "outro")].flatMap { code, uid in
            [series(code + "-loc", uid, "localizer", 1), series(code + "-dwi", uid, "ep2d_diff_TRACEW", 2), series(code + "-flair", uid, "Ax T2 FLAIR", 3)]
        } + [series("h-t1", "hoje", "t1_mprage_sag", 4), series("c-t2", "coluna", "t2_tse_sag", 1)]
        h.settings.set(auto, forKey: AutoOpen.settingsKey)
        h.desk.onSwap = { [weak h] place, series in
            guard let h, let viewer = h.context.stubViewers.first(where: { $0.stubSeries.seriesInstanceUID == place.series }) else { return false }
            h.replace(viewer, series: series, study: place.study)
            return true
        }
    }

    /// O usuário vai até o PACS e clica no exame: o IsiX fecha todas as janelas e abre a primeira série dele.
    @MainActor private func link(_ h: Harness, _ series: String, after seconds: TimeInterval = 2) throws {
        h.advance(seconds)
        for viewer in h.context.stubViewers { h.context.stubClose(viewer) }
        h.advance(1)
        _ = try h.context.stubDatabase.openViewer(forSeries: series)
    }

    /// As séries à mostra; nenhuma pode estar em duas janelas.
    @MainActor private func onScreen(_ h: Harness) -> Set<String> {
        let all = h.context.stubViewers.compactMap(\.stubSeries.seriesInstanceUID)
        XCTAssertEqual(Set(all).count, all.count, "série em dobro: \(all)")
        return Set(all)
    }

    @MainActor private func viewer(_ h: Harness, _ series: String) throws -> IsiXViewer {
        try XCTUnwrap(h.context.stubViewers.first { $0.stubSeries.seriesInstanceUID == series }, series)
    }

    /// O usuário clica em uma janela, que passa para a frente.
    @MainActor private func front(_ h: Harness, _ series: String) throws -> IsiXViewer {
        let window = try viewer(h, series)
        h.context.stubViewers.removeAll { $0 === window }
        h.context.stubViewers.append(window)
        return window
    }

    /// O usuário rola uma série até um corte.
    @MainActor private func scroll(_ h: Harness, _ series: String, to slice: Int) throws {
        h.advance(1)
        let window = try front(h, series)
        try window.setCurrentSlice(slice)
        h.context.stubEmit(.sliceChanged(window.id, try window.currentPosition()), kind: .sliceChanged)
    }

    @MainActor private func slice(_ h: Harness, _ series: String) throws -> Int { try viewer(h, series).currentPosition().slice }

    @MainActor private func press(_ h: Harness, _ keys: String) throws {
        for key in keys { XCTAssertTrue(h.context.stubPress(String(key), viewer: try XCTUnwrap(h.context.stubViewers.last))) }
    }

    private let today: Set<String> = ["h-flair", "h-dwi", "h-t1"]

    // MARK: o anterior que o botão do PACS abre

    func testPriorFromTheLinkEntersBesideTheExamBeingRead() throws {
        try onMain { h in
        load(h)
        try link(h, "h-loc")
        XCTAssertEqual(onScreen(h), today)
        try scroll(h, "h-flair", to: 9)
        try scroll(h, "h-dwi", to: 12)
        try link(h, "a-loc")
        let pair = try XCTUnwrap(h.plugin.pairShown)
        XCTAssertEqual(pair.current, SeriesPlace(study: "hoje", series: "h-dwi"), "a série que se estava rolando")
        XCTAssertEqual(pair.prior, SeriesPlace(study: "antes", series: "a-dwi"))
        XCTAssertEqual(try slice(h, "h-dwi"), 12, "volta no corte em que estava")
        XCTAssertEqual(onScreen(h), ["h-dwi", "a-dwi"], "a janela do localizador passa a mostrar a difusão")
        // U volta ao exame inteiro, como estava, e o anterior sai.
        try press(h, "u")
        XCTAssertNil(h.plugin.pairShown)
        XCTAssertEqual(onScreen(h), today)
        XCTAssertEqual(try slice(h, "h-flair"), 9)
        XCTAssertEqual(h.desk.focus, SeriesPlace(study: "hoje", series: "h-dwi"))
        // E compara de novo com o que acabou de sair.
        _ = try front(h, "h-flair")
        try press(h, "u")
        XCTAssertEqual(h.plugin.pairShown?.prior.study, "antes")
        }
    }

    /// Quem clica de novo quer ver só o exame antigo.
    func testSecondClickOnThePriorOpensItAlone() throws {
        try onMain { h in
        load(h)
        try link(h, "h-loc")
        try link(h, "a-loc")
        XCTAssertNotNil(h.plugin.pairShown)
        try link(h, "a-loc")
        XCTAssertNil(h.plugin.pairShown)
        XCTAssertEqual(onScreen(h), ["a-flair", "a-dwi"])
        XCTAssertTrue(try XCTUnwrap(h.presenter.shown.last?.text).contains("Há um exame mais novo, de 02/12/1971: U põe os dois lado a lado."),
                      h.presenter.shown.last?.text ?? "")
        try press(h, "u")
        XCTAssertEqual(h.plugin.pairShown?.current.study, "hoje")
        XCTAssertEqual(h.plugin.pairShown?.prior.study, "antes")
        try press(h, "u")
        XCTAssertEqual(onScreen(h), today)
        }
    }

    func testWithoutAutomaticArrangementOnlyUPairs() throws {
        try onMain { h in
        load(h, auto: false)
        try link(h, "h-flair")
        try link(h, "a-loc")
        XCTAssertNil(h.plugin.pairShown)
        // O localizador na frente não serve para comparar: vale a série que se lia.
        try press(h, "u")
        XCTAssertEqual(h.plugin.pairShown?.current, SeriesPlace(study: "hoje", series: "h-flair"))
        XCTAssertEqual(h.plugin.pairShown?.prior, SeriesPlace(study: "antes", series: "a-flair"))
        }
    }

    func testPairFromTheLinkSaysWhatItShows() async throws {
        let h = try await MainActor.run { () -> Harness in
            let h = try Harness()
            load(h)
            try link(h, "h-loc")
            try link(h, "a-loc")
            return h
        }
        await MainActor.run { h.plugin.levelTask }?.value
        let shown = await MainActor.run { h.presenter.shown.last }
        XCTAssertEqual(shown?.title, "Exame anterior ao lado")
        XCTAssertTrue(shown?.text.contains("de 28/10/1970") == true, shown?.text ?? "")
    }

    /// O exame antigo é o único com imagem agora: o link abriu a primeira série enquanto as outras chegavam.
    func testPriorStillArrivingAsksToWait() throws {
        try onMain { h in
        load(h, auto: false)
        try link(h, "h-flair")
        let all = h.context.stubDatabase.stubSeries
        h.context.stubDatabase.stubSeries = all.filter { $0.studyInstanceUID != "antes" || $0.seriesInstanceUID == "a-loc" }
        h.context.stubEmit(h.arrival([("antes", "a-loc")], complete: false), kind: .imagesAdded)
        XCTAssertTrue(try h.problem(Command.comparePrior).contains("ainda está chegando"))
        XCTAssertEqual(onScreen(h), ["h-flair"])
        h.context.stubDatabase.stubSeries = all
        h.context.stubEmit(h.arrival([("antes", "a-flair")]), kind: .imagesAdded)
        try press(h, "u")
        XCTAssertEqual(h.plugin.pairShown?.prior, SeriesPlace(study: "antes", series: "a-flair"))
        }
    }

    /// Ao fechar tudo para abrir o link, o IsiX esconde as janelas uma a uma, e outra passa pela frente por um instante.
    func testWindowThatPassesInFrontWhileIsiXClosesIsNotTheOneBeingRead() throws {
        try onMain { h in
        load(h)
        try link(h, "h-loc")
        try scroll(h, "h-flair", to: 9)
        try scroll(h, "h-dwi", to: 12)
        h.advance(1.5)
        let passing = try front(h, "h-flair")
        h.context.stubEmit(.sliceChanged(passing.id, try passing.currentPosition()), kind: .sliceChanged)
        try link(h, "a-loc", after: 0.2)
        XCTAssertEqual(h.plugin.pairShown?.current, SeriesPlace(study: "hoje", series: "h-dwi"))
        }
    }

    /// U antes de o exame ser arrumado: a arrumação, que vem logo depois, não abre as outras séries por cima do par.
    func testPairMadeBeforeTheArrangementStays() throws {
        try onMain { h in
        load(h, auto: false)
        try link(h, "h-flair")
        XCTAssertFalse(h.plugin.joinReplaced("hoje"))
        try press(h, "u")
        XCTAssertTrue(h.plugin.joinReplaced("hoje"))
        }
    }

    func testFinishedExamDoesNotComeBack() throws {
        try onMain { h in
        load(h)
        try link(h, "h-loc")
        try press(h, "nx")
        XCTAssertEqual(h.presenter.shown.last?.title, "Exame concluído", h.presenter.shown.last?.text ?? "")
        try link(h, "a-loc")
        XCTAssertNil(h.plugin.pairShown)
        XCTAssertEqual(onScreen(h), ["a-flair", "a-dwi"])
        try press(h, "u")
        XCTAssertEqual(h.plugin.pairShown?.current.study, "antes", "agora é ele que se lê")
        XCTAssertEqual(h.plugin.pairShown?.prior.study, "antigo")
        }
    }

    func testLinkLongAfterTheExamClosedDoesNotPair() throws {
        try onMain { h in
        load(h)
        try link(h, "h-loc")
        for viewer in h.context.stubViewers { h.context.stubClose(viewer) }
        h.advance(60)
        _ = try h.context.stubDatabase.openViewer(forSeries: "a-loc")
        XCTAssertNil(h.plugin.pairShown)
        XCTAssertEqual(onScreen(h), ["a-flair", "a-dwi"])
        }
    }

    func testExamOfAnotherRegionOpensAlone() throws {
        try onMain { h in
        load(h)
        try link(h, "h-loc")
        try link(h, "c-t2")
        XCTAssertNil(h.plugin.pairShown)
        XCTAssertEqual(onScreen(h), ["c-t2"])
        }
    }

    /// O link abre o exame com a primeira série; o exame que se lia volta na hora, e o par se completa quando o resto chega.
    @MainActor private func linkWhileArriving(_ h: Harness) throws -> [IsiXSeries] {
        load(h)
        try link(h, "h-loc")
        try scroll(h, "h-flair", to: 9)
        let all = h.context.stubDatabase.stubSeries
        h.context.stubDatabase.stubSeries = all.filter { $0.studyInstanceUID != "antes" || $0.seriesInstanceUID == "a-loc" }
        h.context.stubEmit(h.arrival([("antes", "a-loc")], complete: false), kind: .imagesAdded)
        try link(h, "a-loc")
        return all
    }

    func testPriorStillArrivingStandsBesideTheExamAndIsCompleted() throws {
        try onMain { h in
        let all = try linkWhileArriving(h)
        XCTAssertEqual(h.plugin.pairShown?.current, SeriesPlace(study: "hoje", series: "h-flair"))
        XCTAssertEqual(h.plugin.pairShown?.prior, SeriesPlace(study: "antes", series: "a-loc"))
        XCTAssertEqual(try slice(h, "h-flair"), 9)
        XCTAssertEqual(h.presenter.shown.last?.title, "O exame anterior está chegando")
        h.advance(60)
        h.context.stubDatabase.stubSeries = all
        h.context.stubEmit(h.arrival([("antes", "a-flair")]), kind: .imagesAdded)
        XCTAssertEqual(h.plugin.pairShown?.prior, SeriesPlace(study: "antes", series: "a-flair"))
        XCTAssertEqual(onScreen(h), ["h-flair", "a-flair"])
        XCTAssertEqual(h.plugin.pairShown?.isWaiting, false)
        try press(h, "u")
        XCTAssertEqual(onScreen(h), today)
        }
    }

    func testReturningBeforeThePriorArrivesTellsWhenItDoes() throws {
        try onMain { h in
        let all = try linkWhileArriving(h)
        try press(h, "u")
        XCTAssertEqual(onScreen(h), today)
        h.context.stubDatabase.stubSeries = all
        h.context.stubEmit(h.arrival([("antes", "a-flair")]), kind: .imagesAdded)
        XCTAssertEqual(h.presenter.shown.last?.title, "Chegou o exame anterior")
        XCTAssertEqual(onScreen(h), today)
        }
    }

    // MARK: qual dos dois é o anterior

    func testOlderExamInFrontIsThePrior() throws {
        try onMain { h in
        load(h, auto: false)
        _ = try h.context.stubDatabase.openViewer(forSeries: "h-flair")
        _ = try h.context.stubDatabase.openViewer(forSeries: "a-flair")
        try press(h, "u")
        XCTAssertEqual(h.plugin.pairShown?.current, SeriesPlace(study: "hoje", series: "h-flair"))
        XCTAssertEqual(h.plugin.pairShown?.prior, SeriesPlace(study: "antes", series: "a-flair"))
        h.desk.requests = []
        try press(h, "u")
        XCTAssertEqual(h.desk.requests, [.restore], "os dois já estavam na tela: ficam")
        XCTAssertEqual(onScreen(h), ["h-flair", "a-flair"])
        }
    }

    func testPriorOnScreenIsPreferredToTheMostRecent() throws {
        try onMain { h in
        load(h, auto: false)
        _ = try h.context.stubDatabase.openViewer(forSeries: "v-flair")
        _ = try h.context.stubDatabase.openViewer(forSeries: "h-flair")
        try press(h, "u")
        XCTAssertEqual(h.plugin.pairShown?.prior, SeriesPlace(study: "antigo", series: "v-flair"))
        }
    }

    func testLocalizerInFrontGivesWayToTheFirstCommonSeries() throws {
        try onMain { h in
        load(h, auto: false)
        _ = try h.context.stubDatabase.openViewer(forSeries: "v-loc")
        try press(h, "u")
        XCTAssertEqual(h.plugin.pairShown?.current, SeriesPlace(study: "hoje", series: "h-dwi"))
        XCTAssertEqual(h.plugin.pairShown?.prior, SeriesPlace(study: "antigo", series: "v-dwi"))
        XCTAssertEqual(onScreen(h), ["v-dwi", "h-dwi"])
        }
    }

    func testOldestExamIsPairedWithTheNewest() throws {
        try onMain { h in
        load(h, auto: false)
        _ = try h.context.stubDatabase.openViewer(forSeries: "v-flair")
        try press(h, "u")
        XCTAssertEqual(h.plugin.pairShown?.current, SeriesPlace(study: "hoje", series: "h-flair"))
        XCTAssertEqual(h.plugin.pairShown?.prior, SeriesPlace(study: "antigo", series: "v-flair"))
        h.desk.requests = []
        try press(h, "u")
        XCTAssertEqual(h.desk.requests, [.close(["hoje"]), .restore], "sai o que só entrou para comparar")
        XCTAssertEqual(onScreen(h), ["v-flair"])
        }
    }

    // MARK: N Z

    func testZSwapsBackToTheExamThatWasClosed() throws {
        try onMain { h in
        load(h)
        try link(h, "h-loc")
        try scroll(h, "h-t1", to: 5)
        try scroll(h, "h-flair", to: 9)
        try link(h, "o-loc")
        XCTAssertEqual(onScreen(h), ["o-flair", "o-dwi"])
        try press(h, "nz")
        XCTAssertEqual(onScreen(h), today, "o outro paciente sai")
        XCTAssertEqual(try slice(h, "h-t1"), 5)
        XCTAssertEqual(try slice(h, "h-flair"), 9)
        XCTAssertEqual(h.desk.focus, SeriesPlace(study: "hoje", series: "h-flair"))
        try press(h, "nz")
        XCTAssertEqual(onScreen(h), ["o-flair", "o-dwi"])
        }
    }

    /// O exame que acabou de voltar é o que se lê, mesmo que ninguém tenha mexido nele ainda.
    func testZBringsTheExamThatHadJustComeBack() throws {
        try onMain { h in
        load(h)
        try link(h, "h-loc")
        try link(h, "o-loc")
        try press(h, "nz")
        XCTAssertEqual(onScreen(h), today)
        try link(h, "c-t2")
        try press(h, "nz")
        XCTAssertEqual(onScreen(h), today)
        }
    }

    func testZAfterComparingAndAskingForThePriorAlone() throws {
        try onMain { h in
        load(h)
        try link(h, "h-loc")
        try scroll(h, "h-dwi", to: 12)
        try link(h, "a-loc")
        try press(h, "u")
        XCTAssertEqual(onScreen(h), today)
        try link(h, "a-loc")
        XCTAssertEqual(onScreen(h), ["a-flair", "a-dwi"])
        try press(h, "nz")
        XCTAssertEqual(onScreen(h), today)
        }
    }

    /// O exame que ia voltar não abre: o que estava na tela continua nela.
    func testZThatFailsLeavesTheScreenAsItWas() throws {
        try onMain { h in
        load(h)
        try link(h, "h-loc")
        try scroll(h, "h-dwi", to: 12)
        try link(h, "o-loc")
        h.context.stubDatabase.stubUnopenable = today
        try press(h, "nz")
        XCTAssertEqual(onScreen(h), ["o-flair", "o-dwi"])
        XCTAssertEqual(h.presenter.shown.last?.style, .problem)
        h.context.stubDatabase.stubUnopenable = []
        try press(h, "nz")
        XCTAssertEqual(onScreen(h), today)
        XCTAssertEqual(try slice(h, "h-dwi"), 12)
        }
    }

    func testZReopensAFinishedExamWithoutCountingItTwice() throws {
        try onMain { h in
        load(h)
        try link(h, "h-loc")
        try press(h, "nx")
        XCTAssertTrue(onScreen(h).isEmpty)
        try h.context.stubRun(Command.reopen)
        XCTAssertEqual(onScreen(h), today)
        try press(h, "nx")
        XCTAssertEqual(h.plugin.dayCount?.today, 1)
        }
    }

    /// Concluído com o par na tela, o exame volta inteiro, e o anterior, que só entrou para comparar, não.
    func testZAfterFinishingBesideThePriorBringsTheWholeExam() throws {
        try onMain { h in
        load(h)
        try link(h, "h-loc")
        try link(h, "a-loc")
        XCTAssertEqual(h.context.stubViewers.count, 2)
        try press(h, "nx")
        XCTAssertTrue(onScreen(h).isEmpty)
        try h.context.stubRun(Command.reopen)
        XCTAssertEqual(onScreen(h), today)
        }
    }

    func testZDoesNotBringTheExamOpenedOnlyToCompare() throws {
        try onMain { h in
        load(h)
        try link(h, "o-loc")
        try link(h, "h-loc")
        _ = try front(h, "h-flair")
        try press(h, "u")
        XCTAssertEqual(h.plugin.pairShown?.prior.study, "antes")
        try press(h, "u")
        XCTAssertEqual(onScreen(h), today)
        try press(h, "nz")
        XCTAssertEqual(onScreen(h), ["o-flair", "o-dwi"])
        }
    }

    func testZAfterAskingForThePriorAloneBringsTheWholeExam() throws {
        try onMain { h in
        load(h)
        try link(h, "h-loc")
        try link(h, "a-loc")
        try link(h, "a-loc")
        XCTAssertEqual(onScreen(h), ["a-flair", "a-dwi"])
        try press(h, "nz")
        XCTAssertEqual(onScreen(h), today)
        try press(h, "nz")
        XCTAssertEqual(onScreen(h), ["a-flair", "a-dwi"])
        }
    }

    func testReopenedExamKeepsTheSlicesOfThePair() throws {
        try onMain { h in
        load(h)
        try link(h, "h-loc")
        try scroll(h, "h-flair", to: 9)
        try scroll(h, "h-dwi", to: 12)
        try link(h, "a-loc")
        try scroll(h, "h-dwi", to: 15)
        // Outro link no meio da comparação.
        try link(h, "o-loc")
        try press(h, "nz")
        XCTAssertEqual(onScreen(h), today)
        XCTAssertEqual(try slice(h, "h-flair"), 9)
        XCTAssertEqual(try slice(h, "h-dwi"), 15)
        }
    }

    /// Uma miniatura trocou a série da janela, no mesmo lugar do paciente: o exame volta nesse corte, mesmo que ninguém role.
    func testReopenedExamKeepsTheSliceOfASwappedSeries() throws {
        try onMain { h in
        load(h)
        try link(h, "h-loc")
        try scroll(h, "h-dwi", to: 12)
        let window = try front(h, "h-dwi")
        h.replace(window, series: "h-loc", study: "hoje")
        try link(h, "o-loc")
        try press(h, "nz")
        XCTAssertEqual(onScreen(h), today.subtracting(["h-dwi"]).union(["h-loc"]))
        XCTAssertEqual(try slice(h, "h-loc"), 12)
        }
    }

    func testZWithNothingToBringBackOnlyWarns() throws {
        try onMain { h in
        load(h)
        try link(h, "h-loc")
        XCTAssertTrue(try h.problem(Command.reopen).contains("Nenhum outro exame"))
        XCTAssertEqual(onScreen(h), today)
        }
    }

    // MARK: o anterior que chega

    func testArrivalOfThePriorIsTold() throws {
        try onMain { h in
        load(h)
        try link(h, "h-loc")
        h.context.stubEmit(h.arrival([("antes", "a-flair"), ("antes", "a-dwi")]), kind: .imagesAdded)
        XCTAssertEqual(h.presenter.shown.last?.title, "Chegou o exame anterior")
        XCTAssertEqual(h.presenter.shown.last?.text, "É de 28/10/1970: U compara.")
        XCTAssertEqual(onScreen(h), today)
        let shown = h.presenter.shown.count
        h.context.stubEmit(h.arrival([("outro", "o-flair")]), kind: .imagesAdded)
        XCTAssertEqual(h.presenter.shown.count, shown, "exame de outro paciente chega calado")
        }
    }

    /// Sem isto, o laudo diria que não há exame anterior depois de ele ter sido trazido do PACS.
    func testTechniqueLinesFollowThePriorThatArrives() throws {
        try onMain { h in
        load(h)
        let priors = h.context.stubDatabase.stubStudies
        h.context.stubDatabase.stubStudies = priors.filter { $0.studyInstanceUID == "hoje" }
        try link(h, "h-loc")
        try press(h, "nt")
        XCTAssertTrue(try XCTUnwrap(h.presenter.copied.last).contains("Imagens DICOM de exames anteriores indisponíveis."))
        h.context.stubDatabase.stubStudies = priors
        h.context.stubEmit(h.arrival([("antes", "a-flair")]), kind: .imagesAdded)
        try press(h, "nt")
        XCTAssertTrue(try XCTUnwrap(h.presenter.copied.last).contains("do dia 28/10/1970."), h.presenter.copied.last ?? "")
        }
    }
}
