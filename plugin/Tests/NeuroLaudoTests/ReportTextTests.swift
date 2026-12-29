import XCTest
import IsiXPluginKit
@testable import NeuroLaudo

/// O texto para o laudo: as frases guardadas por exame e o comando que as junta.
final class ReportTextTests: XCTestCase {
    private func onMain(_ body: @MainActor (Harness) throws -> Void) throws {
        try MainActor.assumeIsolated { try body(Harness()) }
    }

    // As frases no formato do DF Star, a clínica usada sem escolha.
    private let midline = "Estruturas da linha média: desvio de 6,2 mm para a esquerda."
    private let hematoma = "Hematoma: medindo 4,0 x 3,0 x 2,0 cm, com volume estimado de 12,5 mL (A x B x C x 0,52)."
    private let evans = "Sistema ventricular: índice de Evans de 0,35 (acima de 0,30, sugerindo ventriculomegalia)."

    // MARK: núcleo

    func testBookKeepsTheLastOfEachKindInReportOrder() {
        var book = ReportBook()
        XCTAssertTrue(book.isEmpty)
        book.record(ReportEntry(kind: .volumetry, sentence: "V"))
        book.record(ReportEntry(kind: .evans, sentence: "E1"))
        book.record(ReportEntry(kind: .midline, sentence: "L", warning: "aviso"))
        book.record(ReportEntry(kind: .evans, sentence: "E2"))
        XCTAssertEqual(book.text(for: .sabin), "L\nE2\nV")
        XCTAssertEqual(book.warnings, ["aviso"])
        book.remove(.midline)
        XCTAssertEqual(book.text(for: .dfStar), "E2\nV")
        XCTAssertTrue(book.warnings.isEmpty)
    }

    func testStoreForgetsTheOldestStudiesAndEmptyBooks() {
        var store = ReportStore()
        for n in 0...ReportStore.capacity {
            store.record(ReportEntry(kind: .evans, sentence: "E\(n)"), study: "s\(n)")
        }
        XCTAssertNil(store.book(for: "s0"))
        XCTAssertEqual(store.book(for: "s1")?.text(for: .sabin), "E1")
        XCTAssertEqual(store.recent.count, ReportStore.capacity)
        // Medir de novo um exame antigo o traz para o fim da fila.
        store.record(ReportEntry(kind: .midline, sentence: "L"), study: "s1")
        XCTAssertEqual(store.lastStudy, "s1")
        store.remove(.midline, study: "s1")
        store.remove(.evans, study: "s1")
        XCTAssertNil(store.book(for: "s1"))
        XCTAssertNotEqual(store.lastStudy, "s1")
    }

    func testHematomaWarningIsSeparateFromTheSentence() throws {
        let a = Segment(start: Vec3(x: 0, y: 0, z: 0), end: Vec3(x: 40, y: 0, z: 0))
        let b = Segment(start: Vec3(x: 0, y: 0, z: 0), end: Vec3(x: 21.2, y: 21.2, z: 0))
        let result = try NeuroMeasures.hematoma(a: a, b: b, c: Segment(start: a.start, end: Vec3(x: 0, y: 0, z: 10)))
        XCTAssertFalse(result.sentence.contains("Atenção"))
        XCTAssertTrue(try XCTUnwrap(result.warning).contains("45°"))
        XCTAssertEqual(result.summary, result.sentence + " " + (result.warning ?? ""))
    }

    // MARK: comando

    /// Evans, linha média e hematoma no mesmo exame, uma medida de cada vez, como o usuário faria.
    @MainActor private func measureAll(_ h: Harness, _ viewer: IsiXViewer) throws {
        h.addLine(viewer, 40, 200, 160, 200)      // 120 mm
        h.addLine(viewer, 80, 180, 122, 180)      // 42 mm
        try h.context.stubRun(NeuroLaudoPlugin.Command.evans)
        viewer.stubROIs.removeAll()
        h.addLine(viewer, 100, 20, 100, 190)
        h.addPoint(viewer, 106.2, 100)
        try h.context.stubRun(NeuroLaudoPlugin.Command.midline)
        viewer.stubROIs.removeAll()
        h.addLine(viewer, 100, 100, 140, 100)
        h.addLine(viewer, 120, 85, 120, 115)
        h.addLine(h.addCoronal(), 120, 90, 120, 110)
        try h.context.stubRun(NeuroLaudoPlugin.Command.hematoma)
    }

    func testReportTextJoinsTheStudyMeasuresInReportOrder() throws {
        try onMain { h in
        h.loadStudies()
        let viewer = h.addViewer()
        try measureAll(h, viewer)
        try h.context.stubRun(NeuroLaudoPlugin.Command.reportText)
        let outcome = try XCTUnwrap(h.presenter.shown.last)
        XCTAssertEqual(outcome.title, "Texto para o laudo")
        XCTAssertEqual(outcome.copyText, [midline, hematoma, evans].joined(separator: "\n"))
        XCTAssertTrue(outcome.text.hasPrefix(try XCTUnwrap(outcome.copyText)))
        XCTAssertTrue(outcome.text.contains("DF Star · MR de "), outcome.text)
        XCTAssertFalse(outcome.text.contains("P1"))           // nada do paciente
        }
    }

    func testRemeasuringReplacesAndEachStudyHasItsOwnText() throws {
        try onMain { h in
        let first = h.addViewer(study: "study-1")
        h.addLine(first, 40, 200, 160, 200)
        h.addLine(first, 80, 180, 122, 180)
        try h.context.stubRun(NeuroLaudoPlugin.Command.evans)
        first.stubROIs.removeAll()
        h.addLine(first, 40, 200, 160, 200)
        h.addLine(first, 80, 180, 116, 180)       // 36 mm: 0,30
        try h.context.stubRun(NeuroLaudoPlugin.Command.evans)

        let second = h.addViewer(study: "study-2", series: "series-2")
        try h.context.stubRun(NeuroLaudoPlugin.Command.reportText, viewer: second)
        let empty = try XCTUnwrap(h.presenter.shown.last)
        XCTAssertEqual(empty.style, .problem)
        XCTAssertNil(empty.copied, "sem medidas, a área de transferência fica como está")

        try h.context.stubRun(NeuroLaudoPlugin.Command.reportText, viewer: first)
        let text = try XCTUnwrap(h.presenter.shown.last?.copyText)
        XCTAssertTrue(text.hasPrefix("Sistema ventricular: índice de Evans de 0,30"), text)
        XCTAssertFalse(text.contains("0,35"))
        XCTAssertFalse(text.contains("\n"))
        }
    }

    func testWithoutAnOpenSeriesTheLastMeasuredStudyIsShown() throws {
        try onMain { h in
        let viewer = h.addViewer()
        h.addLine(viewer, 40, 200, 160, 200)
        h.addLine(viewer, 80, 180, 122, 180)
        try h.context.stubRun(NeuroLaudoPlugin.Command.evans)
        h.context.stubViewers.removeAll()
        try h.context.stubRun(NeuroLaudoPlugin.Command.reportText)
        XCTAssertEqual(h.presenter.shown.last?.copyText, evans)
        }
    }

    func testHematomaWarningStaysOutOfTheCopiedText() throws {
        try onMain { h in
        let viewer = h.addViewer()
        h.addLine(viewer, 100, 100, 140, 100)
        h.addLine(viewer, 100, 100, 121.2, 121.2)  // 45°: o método pede perpendiculares
        h.addLine(h.addCoronal(), 120, 90, 120, 110)
        try h.context.stubRun(NeuroLaudoPlugin.Command.hematoma)
        XCTAssertTrue(try XCTUnwrap(h.presenter.shown.last).text.contains("Atenção"))
        try h.context.stubRun(NeuroLaudoPlugin.Command.reportText)
        let outcome = try XCTUnwrap(h.presenter.shown.last)
        XCTAssertFalse(try XCTUnwrap(outcome.copyText).contains("Atenção"))
        XCTAssertTrue(outcome.text.contains("Antes de colar, confira:\n• Atenção"), outcome.text)
        }
    }

    func testAspectsChangesGoToTheTextOfTheStudyWhereThePanelWasOpened() throws {
        try onMain { h in
        h.addViewer(study: "study-1")
        try h.context.stubRun(NeuroLaudoPlugin.Command.aspects)
        XCTAssertEqual(h.presenter.aspectsStudy, "study-1")
        // O painel diz para onde vai a pontuação.
        let opening = try XCTUnwrap(h.presenter.aspectsNote)
        XCTAssertTrue(opening.hasPrefix("Vai para o texto para o laudo do exame"), opening)
        let choice = AspectsChoice(affected: ["I", "M2"], side: .left)
        XCTAssertEqual(h.presenter.aspectsChange?(choice), opening)
        try h.context.stubRun(NeuroLaudoPlugin.Command.reportText)
        XCTAssertEqual(h.presenter.shown.last?.copyText,
                       "ASPECTS: 8 (território da artéria cerebral média esquerda; acometimento de: I, M2).")
        // Limpar o painel tira o ASPECTS do texto.
        _ = h.presenter.aspectsChange?(nil)
        try h.context.stubRun(NeuroLaudoPlugin.Command.reportText)
        XCTAssertEqual(h.presenter.shown.last?.copyText, "")
        }
    }

    func testAspectsIsNotSavedWhileAnotherStudyIsInFront() throws {
        try onMain { h in
        h.addViewer(study: "study-1")
        try h.context.stubRun(NeuroLaudoPlugin.Command.aspects)
        // O usuário deixa o painel aberto e passa para outro exame.
        h.addViewer(study: "study-2", series: "series-2")
        let note = try XCTUnwrap(h.presenter.aspectsChange?(AspectsChoice(affected: ["M2"], side: .right)))
        XCTAssertTrue(note.hasPrefix("A janela da frente é de outro exame"), note)
        XCTAssertNil(h.plugin.reports.book(for: "study-1"))
        XCTAssertNil(h.plugin.reports.book(for: "study-2"))
        // De volta ao exame do painel, a mudança seguinte é guardada nele.
        h.context.stubViewers.removeLast()
        let choice = AspectsChoice(affected: ["M2", "M3"], side: .right)
        _ = h.presenter.aspectsChange?(choice)
        XCTAssertEqual(h.plugin.reports.book(for: "study-1")?.text(for: .sabin), choice.styled[.sabin])
        }
    }

    func testAspectsWithoutAStudySaysThatNothingIsSaved() throws {
        try onMain { h in
        try h.context.stubRun(NeuroLaudoPlugin.Command.aspects)     // nenhuma série aberta
        XCTAssertNil(h.presenter.aspectsStudy)
        XCTAssertTrue(try XCTUnwrap(h.presenter.aspectsNote).hasPrefix("Nenhum exame identificado"))
        // Abrir o exame depois não muda o painel: é preciso chamar o ASPECTS de novo.
        h.addViewer(study: "study-1")
        let note = try XCTUnwrap(h.presenter.aspectsChange?(AspectsChoice(affected: ["C"], side: .left)))
        XCTAssertTrue(note.hasPrefix("Nenhum exame identificado"), note)
        XCTAssertNil(h.plugin.reports.lastStudy)
        }
    }

    func testMeasureOfASeriesWithoutStudySaysItWasNotSaved() throws {
        try onMain { h in
        let viewer = h.addViewer(study: nil)
        h.addLine(viewer, 40, 200, 160, 200)
        h.addLine(viewer, 80, 180, 122, 180)
        try h.context.stubRun(NeuroLaudoPlugin.Command.evans)
        let shown = try XCTUnwrap(h.presenter.shown.last)
        XCTAssertTrue(shown.text.hasSuffix(ReportCommands.notRecordedNote), shown.text)
        // Copiar continua levando só a medida.
        let copied = try XCTUnwrap(shown.copyText)
        XCTAssertEqual(copied, evans)
        XCTAssertFalse(copied.contains(ReportCommands.notRecordedNote))
        XCTAssertNil(h.plugin.reports.lastStudy)
        }
    }

    func testFrontWindowWithoutStudyShowsTheLastMeasuredStudyWithANote() throws {
        try onMain { h in
        let viewer = h.addViewer()
        h.addLine(viewer, 40, 200, 160, 200)
        h.addLine(viewer, 80, 180, 122, 180)
        try h.context.stubRun(NeuroLaudoPlugin.Command.evans)
        let loose = h.addViewer(study: nil, series: "loose")
        try h.context.stubRun(NeuroLaudoPlugin.Command.reportText, viewer: loose)
        let outcome = try XCTUnwrap(h.presenter.shown.last)
        XCTAssertEqual(outcome.copyText, evans)
        XCTAssertTrue(outcome.text.contains(ReportCommands.unidentifiedFrontNote), outcome.text)
        }
    }

    func testDeactivateForgetsTheTexts() throws {
        try onMain { h in
        let viewer = h.addViewer()
        h.addLine(viewer, 40, 200, 160, 200)
        h.addLine(viewer, 80, 180, 122, 180)
        try h.context.stubRun(NeuroLaudoPlugin.Command.evans)
        XCTAssertNotNil(h.plugin.reports.book(for: "study-1"))
        h.plugin.deactivate()
        XCTAssertNil(h.plugin.reports.book(for: "study-1"))
        }
    }

    // MARK: clínica

    func testPhrasesFollowEachClinicMask() throws {
        let shift = ClinicPhrases.midline(MidlineShiftResult(shiftMM: 6.2, side: .left))
        XCTAssertEqual(shift[.sabin], "Desvio das estruturas da linha média de 6,2 mm para a esquerda.")
        XCTAssertEqual(shift[.dfStar], "Estruturas da linha média: desvio de 6,2 mm para a esquerda.")
        let none = ClinicPhrases.midline(MidlineShiftResult(shiftMM: 0.2, side: .indeterminate))
        XCTAssertEqual(none[.sabin], "Estruturas da linha média sem desvio significativo.")
        let evans = ClinicPhrases.evans(EvansResult(hornsMM: 42, skullMM: 120))
        XCTAssertEqual(evans[.sabin], "Índice de Evans de 0,35 (acima de 0,30, sugerindo ventriculomegalia).")
        XCTAssertEqual(evans[.dfStar], "Sistema ventricular: índice de Evans de 0,35 (acima de 0,30, sugerindo ventriculomegalia).")
        let blood = ClinicPhrases.hematoma(HematomaResult(aMM: 40, bMM: 30, cMM: 20, smallestAngleDegrees: 90))
        XCTAssertEqual(blood[.dfStar], "Hematoma: medindo 4,0 x 3,0 x 2,0 cm, com volume estimado de 12,5 mL (A x B x C x 0,52).")
        XCTAssertEqual(try ClinicPhrases.aspects(affected: [], side: .right)[.sabin],
                       "ASPECTS: 10 (território da artéria cerebral média direita, sem sinais de isquemia precoce).")
    }

    func testClinicChoiceIsRememberedAndAppliesToMeasuresAlreadyMade() throws {
        try onMain { h in
        let viewer = h.addViewer()
        h.addLine(viewer, 40, 200, 160, 200)
        h.addLine(viewer, 80, 180, 122, 180)
        try h.context.stubRun(NeuroLaudoPlugin.Command.evans)
        try h.context.stubRun(NeuroLaudoPlugin.Command.reportText)
        // Sem escolha, vale o DF Star, a principal.
        XCTAssertTrue(try XCTUnwrap(h.presenter.shown.last?.copyText).hasPrefix("Sistema ventricular: índice de Evans"))
        XCTAssertTrue(try XCTUnwrap(h.presenter.shown.last?.text).contains("DF Star"))
        try h.context.stubRun(NeuroLaudoPlugin.Command.clinicToggle)
        XCTAssertTrue(try XCTUnwrap(h.presenter.shown.last?.text).contains("Sabin"))
        XCTAssertEqual(h.settings.bool(forKey: ReportCommands.clinicSettingsKey), true)
        try h.context.stubRun(NeuroLaudoPlugin.Command.reportText)
        XCTAssertTrue(try XCTUnwrap(h.presenter.shown.last?.copyText).hasPrefix("Índice de Evans de 0,"))
        try h.context.stubRun(NeuroLaudoPlugin.Command.clinicToggle)
        XCTAssertEqual(h.plugin.clinic, .dfStar)
        }
    }

    // MARK: índice do corpo caloso

    func testCallosalIndexUsesTheLongestLineAsTheLength() throws {
        let segments = [Segment(start: Vec3(x: 0, y: 0, z: 0), end: Vec3(x: 0, y: 70, z: 0)),
                        Segment(start: Vec3(x: 0, y: 0, z: 0), end: Vec3(x: 0, y: 0, z: 12)),
                        Segment(start: Vec3(x: 0, y: 0, z: 0), end: Vec3(x: 0, y: 0, z: 6)),
                        Segment(start: Vec3(x: 0, y: 0, z: 0), end: Vec3(x: 0, y: 0, z: 10))]
        let result = try NeuroMeasures.callosalIndex(segments)
        XCTAssertEqual(result.index, 0.4, accuracy: 1e-9)
        XCTAssertEqual(ClinicPhrases.callosal(result)[.sabin], "Índice do corpo caloso (1): 0,40.")
        XCTAssertThrowsError(try NeuroMeasures.callosalIndex(Array(segments.prefix(3))))
    }

    func testCallosalIndexCommandGoesToTheReportText() throws {
        try onMain { h in
        let viewer = h.addViewer(modality: "MR")
        h.addLine(viewer, 20, 100, 160, 100)    // diâmetro anteroposterior
        h.addLine(viewer, 30, 90, 30, 114)      // joelho
        h.addLine(viewer, 90, 95, 90, 107)      // corpo
        h.addLine(viewer, 150, 90, 150, 110)    // esplênio
        try h.context.stubRun(NeuroLaudoPlugin.Command.callosal)
        XCTAssertTrue(try XCTUnwrap(h.presenter.shown.last?.text).hasPrefix("Índice do corpo caloso: 0,40"))
        try h.context.stubRun(NeuroLaudoPlugin.Command.reportText)
        XCTAssertEqual(h.presenter.shown.last?.copyText, "Corpo caloso: índice do corpo caloso de 0,40.")
        }
    }

    // MARK: escala de Scheltens

    func testScheltensSentencesFollowTheScoresOfEachSide() throws {
        XCTAssertNil(MTAScore(left: 5, right: 0))
        let normal = try XCTUnwrap(MTAScore(left: 1, right: 1))
        XCTAssertEqual(normal.styled[.sabin],
                       "Hipocampos com volume preservado pela análise qualitativa (MTA 1 bilateralmente pela escala de Scheltens).")
        let right = try XCTUnwrap(MTAScore(left: 1, right: 3))
        XCTAssertEqual(right.styled[.sabin], "Redução volumétrica do hipocampo direito pela análise qualitativa "
                       + "(MTA 3 à direita e 1 à esquerda pela escala de Scheltens).")
        XCTAssertEqual(right.styled[.dfStar], "Hipocampos: redução volumétrica do hipocampo direito pela análise visual "
                       + "(MTA 3 à direita e 1 à esquerda, escala de Scheltens).")
        let both = try XCTUnwrap(MTAScore(left: 2, right: 2))
        XCTAssertEqual(both.styled[.dfStar], "Hipocampos: redução volumétrica pela análise visual (MTA 2 bilateralmente, escala de Scheltens).")
    }

    func testScalesCommandGoesToTheReportText() throws {
        try onMain { h in
        let viewer = h.addViewer(modality: "MR")
        try h.context.stubRun(NeuroLaudoPlugin.Command.scales)
        XCTAssertTrue(h.presenter.shown.isEmpty)    // cancelado: nada mostrado nem guardado
        var answer = VisualScales()
        answer.fazekasPeriventricular = 1
        answer.fazekasDeep = 2
        answer.mtaRight = 3
        answer.mtaLeft = 2
        h.presenter.scalesAnswer = answer
        try h.context.stubRun(NeuroLaudoPlugin.Command.scales)
        let shown = try XCTUnwrap(h.presenter.shown.last)
        let mta = "Hipocampos: redução volumétrica pela análise visual (MTA 3 à direita e 2 à esquerda, escala de Scheltens)."
        XCTAssertTrue(try XCTUnwrap(shown.copyText).hasSuffix(mta), shown.text)
        XCTAssertEqual(h.presenter.copied.last, shown.copyText)     // já vai para a área de transferência
        XCTAssertTrue(shown.text.contains("antes dos 75 anos"))
        XCTAssertFalse(try XCTUnwrap(shown.copyText).contains("75 anos"))
        h.addLine(viewer, 20, 100, 160, 100)
        h.addLine(viewer, 30, 90, 30, 114)
        h.addLine(viewer, 90, 95, 90, 107)
        h.addLine(viewer, 150, 90, 150, 110)
        try h.context.stubRun(NeuroLaudoPlugin.Command.callosal)
        try h.context.stubRun(NeuroLaudoPlugin.Command.reportText)
        let lines = try XCTUnwrap(h.presenter.shown.last?.copyText).components(separatedBy: "\n")
        XCTAssertTrue(lines.contains("Corpo caloso: índice do corpo caloso de 0,40."), "\(lines)")
        XCTAssertEqual(lines.last, mta)
        // Reabrir as escalas começa das notas dadas; tirar todas tira as frases do exame.
        h.presenter.scalesAnswer = VisualScales()
        try h.context.stubRun(NeuroLaudoPlugin.Command.scales)
        XCTAssertEqual(h.plugin.scales["study-1"], VisualScales())
        try h.context.stubRun(NeuroLaudoPlugin.Command.reportText)
        XCTAssertEqual(h.presenter.shown.last?.copyText, "Corpo caloso: índice do corpo caloso de 0,40.")
        }
    }

    /// Cada nota entra no texto do exame na hora, como no ASPECTS: fechar o painel sem Enter não perde o que foi dado.
    func testScalesAreKeptAsTheyAreGiven() throws {
        try onMain { h in
        h.addViewer(modality: "MR")
        try h.context.stubRun(NeuroLaudoPlugin.Command.scales)
        let changed = try XCTUnwrap(h.presenter.scalesChanged)
        var given = VisualScales()
        given.fazekasPeriventricular = 1
        given.fazekasDeep = 2
        changed(given)
        XCTAssertEqual(h.plugin.scales["study-1"], given)
        XCTAssertEqual(h.plugin.reports.book(for: "study-1")?.ordered.map(\.kind), [.fazekas])
        XCTAssertTrue(h.presenter.shown.isEmpty && h.presenter.copied.isEmpty, "sem aviso a cada nota")
        changed(VisualScales())
        XCTAssertTrue(h.plugin.reports.book(for: "study-1")?.ordered.isEmpty ?? true)
        }
    }
}
