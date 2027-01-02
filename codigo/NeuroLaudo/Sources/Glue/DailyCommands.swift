//  NeuroLaudo — o que cada comando do dia a dia faz. Todos passam por `NeuroLaudoPlugin.perform`, que transforma um erro em aviso.

#if canImport(AppKit)
import AppKit
#endif
import Foundation
import IsiXPluginKit

extension NeuroLaudoPlugin {
    static let digitsKey = "NeuroLaudoNumerosTC"
    static let closePreviousKey = "NeuroLaudoFecharAnterior"
    static let panelOpenKey = "NeuroLaudoPainelAberto"
    /// Opção que só existe no painel: fechar o paciente anterior quando se abre outro.
    static let closePreviousOption = "fechar-anterior"
    static let fetchPriorKey = "NeuroLaudoTrazerAnterior"
    static let fetchPriorOption = "trazer-anterior"
    static let globalKeysKey = "NeuroLaudoTeclasNoLaudo"
    static let globalKeysOption = "teclas-no-laudo"
    /// Por quanto tempo o segundo X conclui o exame com séries por abrir.
    static let finishConfirmSeconds: TimeInterval = 20
    /// Um N X logo depois de outro pode ser engano: o exame que ficou na tela só é concluído com mais um.
    static let finishAgainSeconds: TimeInterval = 5
    /// Ao rolar, de quanto em quanto tempo se pergunta ao IsiX qual é a janela da frente.
    static let frontCheckSeconds: TimeInterval = 0.25

    // MARK: medidas

    /// Mostra um resultado, guarda a frase dele no texto do exame e a copia no formato da clínica.
    func present(_ outcome: MeasureOutcome, study: String?, in window: NSWindow?) {
        if outcome.entry != nil, let study { uncopied.insert(study) }
        presenter?.show(ReportCommands.record(outcome, study: study, in: &reports, style: clinic), in: window)
    }

    func record(_ entry: ReportEntry, study: String) {
        reports.record(entry, study: study)
        uncopied.insert(study)
    }

    private func sameStudy(as viewer: IsiXViewer) -> [IsiXViewer] {
        ViewerMeasures.viewersOfSameStudy(as: viewer, among: (try? context?.openViewers()) ?? [viewer])
    }

    /// Com os dois exames do U na tela, a janela do anterior responde pelo exame atual, que é o do laudo.
    func examViewer(_ viewer: IsiXViewer?) -> IsiXViewer? {
        guard let viewer, let roles, place(of: viewer)?.study == roles.prior else { return viewer }
        let open = ((try? context?.openViewers()) ?? []).filter { !closingViewers.contains($0.id) }
        return open.first { $0.id == pairShown?.viewer } ?? open.first { place(of: $0)?.study == roles.current } ?? viewer
    }

    /// A janela que responde pelo exame da frente.
    private var frontExamViewer: IsiXViewer? { examViewer(try? context?.frontmostViewer()) }

    /// Mede no exame da janela e mostra. Com o par do U na tela, mede os dois exames e a frase sai com a comparação.
    /// `run` recebe a janela, as janelas do mesmo exame e o número da lesão, se já se sabe qual é.
    func measured(_ viewer: IsiXViewer?, _ window: NSWindow?, _ run: (IsiXViewer, [IsiXViewer], Int?) throws -> MeasureOutcome) throws {
        guard let viewer else { return }
        // O que está desenhado em um MPR que perdeu a série não chega aqui: melhor dizer do que medir só o resto.
        if desk?.isReconstructionInFront == true, let front = ((try? context?.mprWindows()) ?? []).first, (try? front.snapshot()) == nil {
            throw PluginFailure("A série deste MPR deu lugar a outra, e o IsiX não informa mais o que está desenhado nele. "
                + "Aponte o lugar em uma série do exame e aperte Y: o MPR abre de novo.")
        }
        let open = (try? context?.openViewers()) ?? []
        guard let pair = pairShown, [pair.viewer, pair.priorViewer].contains(viewer.id),
              let current = open.first(where: { $0.id == pair.viewer }), let prior = open.first(where: { $0.id == pair.priorViewer }),
              // Nada desenhado no exame atual: vale a janela em que se está.
              var outcome = try? measuredOnce(current, run) else {
            return present(try measuredOnce(viewer, run), study: ReportCommands.study(of: viewer), in: window)
        }
        // Só as lesões e as curvaturas têm número: com outra medida no exame atual, a do anterior recebe o dela.
        let number = outcome.entry.flatMap { $0.kind == .lesion || $0.kind == .cobb ? $0.number : nil }
        if let before = try? run(prior, sameStudy(as: prior), number), !isElsewhere(before, than: outcome, in: current) {
            let date = (try? context?.database().study(withInstanceUID: pair.prior.study))?.studyDate
            outcome = outcome.compared(with: before, on: date.map(Fmt.date))
        }
        present(outcome, study: pair.current.study, in: window)
    }

    /// As linhas de uma lesão que passaram a ser de outra medida (N H depois de G, ou duas lesões que viraram uma) mudam de nome, e a
    /// frase dela sai do texto.
    private func measuredOnce(_ viewer: IsiXViewer, _ run: (IsiXViewer, [IsiXViewer], Int?) throws -> MeasureOutcome) throws -> MeasureOutcome {
        let viewers = sameStudy(as: viewer), before = numbersInUse(viewers)
        let outcome = try run(viewer, viewers, nil)
        guard !before.lesions.isEmpty || !before.curves.isEmpty, let study = ReportCommands.study(of: viewer) else { return outcome }
        let after = numbersInUse(viewers)
        for number in before.lesions.subtracting(after.lesions) { reports.remove(.lesion, number: number, study: study) }
        for number in before.curves.subtracting(after.curves) { reports.remove(.cobb, number: number, study: study) }
        return outcome
    }

    /// A marca guardada no exame anterior pode ser de outra lesão com o mesmo número: longe desta, não é comparada.
    /// As linhas que o usuário acabou de desenhar valem sempre.
    private func isElsewhere(_ before: MeasureOutcome, than now: MeasureOutcome, in viewer: IsiXViewer) -> Bool {
        guard before.isKnownMark, now.entry?.kind == .lesion, let old = before.entry?.place, let new = now.entry?.place,
              let geometry = try? viewer.geometry() else { return false }
        // Com os MPR dos dois exames alinhados, sabe-se onde cada ponto de um está no outro.
        if let move = planes?.move { return (move.apply(new.center) - old.center).length > 20 }
        let shift = new.center - old.center, x = shift.dot(Vec3(geometry.rowDirection)), y = shift.dot(Vec3(geometry.columnDirection))
        return (x * x + y * y).squareRoot() > 20
    }

    func measure(_ viewer: IsiXViewer?, _ window: NSWindow?) throws {
        try measured(viewer, window) { front, viewers, number in
            let book = ReportCommands.study(of: front).flatMap { reports.book(for: $0) }, marked = numbersInUse(viewers)
            // As marcas ficam guardadas no IsiX, mesmo depois de fechado: o número delas não se repete.
            func next(_ kind: ReportEntry.Kind, _ marked: Set<Int>) -> Int { number ?? max(book?.numbers(of: kind).last ?? 0, marked.max() ?? 0) + 1 }
            var scene = measureScene(front, viewers)
            scene.nextLesion = next(.lesion, marked.lesions)
            scene.nextCurve = next(.cobb, marked.curves)
            // Com o número já escolhido (o par com o exame anterior), vale ele.
            scene.erased = number != nil ? [] : (book?.ordered ?? []).filter { entry in
                !(entry.kind == .cobb ? marked.curves : marked.lesions).contains(entry.number) && Self.isErased(entry, from: viewers)
            }
            return try MeasureCommand.run(scene)
        }
    }

    /// As marcas desta medida, que não aparecem em nenhuma janela, foram apagadas? Só se a série em que estavam continua aberta, no mesmo
    /// plano: com ela fechada, as marcas continuam guardadas no IsiX.
    private static func isErased(_ entry: ReportEntry, from viewers: [IsiXViewer]) -> Bool {
        guard let place = entry.place, let series = place.series else { return false }
        return viewers.contains { viewer in
            guard let shown = try? viewer.series(), shown.seriesInstanceUID == series, shown.phaseCount <= 1,
                  let geometry = try? viewer.geometry() else { return false }
            return MeasurePlace.areParallel(geometry.normal, place.normal)
        }
    }

    private func numbersInUse(_ viewers: [IsiXViewer]) -> (lesions: Set<Int>, curves: Set<Int>) {
        MeasureCommand.numbersInUse(in: viewers, (try? context?.mprWindows()) ?? [])
    }

    /// O que está aberto do exame desta janela, para medir.
    func measureScene(_ front: IsiXViewer, _ viewers: [IsiXViewer]) -> MeasureCommand.Scene {
        MeasureCommand.Scene(front: front, viewers: viewers, reconstructions: (try? context?.mprWindows()) ?? [],
                             isReconstructionInFront: desk?.isReconstructionInFront ?? false,
                             name: { [weak self] in HeaderReader.name(of: $0, database: try? self?.context?.database()) },
                             regions: { [weak self] in self?.regions(of: front) ?? [] })
    }

    /// As regiões do exame de uma janela: pelo nome dele, pelas séries ou, sem o banco de dados, pelo nome da série aberta.
    private func regions(of viewer: IsiXViewer) -> [StudyRegion] {
        if let study = ReportCommands.study(of: viewer), let database = try? context?.database(),
           let exam = try? database.study(withInstanceUID: study) {
            let name = CompareCommand.info(exam, database: database).description, named = StudyRegion.regions(study: name, series: [])
            // O nome costuma bastar; sem ele, é preciso ler os cabeçalhos das séries.
            let found = named.isEmpty ? StudyRegion.regions(study: name, series: (try? HeaderReader.series(inStudy: study, database: database)) ?? []) : named
            if !found.isEmpty { return found }
        }
        return StudyRegion.found(in: HeaderReader.name(of: viewer, database: try? context?.database()))
    }

    /// Liga e desliga a marcação dos níveis da coluna.
    func markLevels(_ viewer: IsiXViewer?) throws {
        guard let levels, let viewer else { return }
        if levels.isMarking(ReportCommands.study(of: viewer)) { return levels.finish() }
        try levels.start(viewer)
        presenter?.hideNotice()
    }

    /// O disco em que a contagem da coluna começa em uma janela, pelo nome da série ou, se ele não diz a parte, pelo do exame.
    func firstDisc(of viewer: IsiXViewer) -> DiscLevel {
        let exam = ReportCommands.study(of: viewer).flatMap { uid in
            (try? context?.database()).flatMap { database in
                (try? database.study(withInstanceUID: uid)).map { CompareCommand.info($0, database: database).description }
            }
        }
        return StudyPart.firstDisc(series: HeaderReader.name(of: viewer, database: try? context?.database()), exam: (exam ?? "") ?? "")
    }

    func hematoma(_ viewer: IsiXViewer?, _ window: NSWindow?) throws {
        try measured(viewer, window) { front, viewers, _ in try ViewerMeasures.hematoma(measureScene(front, viewers)) }
    }

    func stenosis(_ viewer: IsiXViewer?, _ window: NSWindow?) throws {
        try measured(viewer, window) { front, viewers, _ in try MeasureCommand.stenosis(measureScene(front, viewers)) }
    }

    func openAspects(_ viewer: IsiXViewer?) {
        let study = ReportCommands.study(of: viewer)
        let label = study.flatMap { ReportCommands.examLabel($0, database: try? context?.database()) }
        let note = ReportCommands.aspectsNote(ReportCommands.aspectsDestination(panel: study, front: study), label: label)
        toolStudy = study
        presenter?.showAspects(for: study, note: note, actions: AspectsActions(
            changed: { [weak self] choice in
                guard let self else { return "" }
                return ReportCommands.aspectsNote(self.recordAspects(choice, panelStudy: study), label: label)
            },
            sentence: { [weak self] in $0.sentence(for: self?.clinic ?? .standard) },
            done: { [weak self] choice in
                guard let self else { return }
                let destination = self.recordAspects(choice, panelStudy: study), sentence = choice.sentence(for: self.clinic)
                // Se a pontuação não foi guardada no exame, o aviso diz por quê.
                var isKept = false
                if case .study = destination { isKept = true }
                let text = isKept ? sentence : sentence + "\n" + ReportCommands.aspectsNote(destination, label: label)
                self.presenter?.show(MeasureOutcome(title: "ASPECTS", text: text, copyText: sentence), in: nil)
            }))
    }

    /// Guarda a pontuação no exame do painel, se ele ainda for o da frente.
    private func recordAspects(_ choice: AspectsChoice?, panelStudy: String?) -> ReportCommands.AspectsDestination {
        let front = ReportCommands.study(of: frontExamViewer)
        let destination = ReportCommands.aspectsDestination(panel: panelStudy, front: front)
        if case .study(let study) = destination {
            if let choice, !choice.sentence.isEmpty {
                record(ReportEntry(kind: .aspects, sentence: choice.sentence, styled: choice.styled), study: study)
            } else {
                reports.remove(.aspects, study: study)
            }
            refreshPanel()
        }
        return destination
    }

    func openScales(_ viewer: IsiXViewer?, _ window: NSWindow?) throws {
        let study = ReportCommands.study(of: viewer)
        toolStudy = study
        presenter?.askScales(study.flatMap { scales[$0] } ?? VisualScales(), in: window, onChange: { [weak self] scales in
            self?.keepScales(scales, study: study)
        }, onDone: { [weak self] scales in
            self?.scalesDone(scales, study: study, window: window)
        })
    }

    /// Guarda as notas no exame do painel e refaz as frases delas.
    private func keepScales(_ given: VisualScales, study: String?) {
        guard let study else { return }
        scales[study] = given
        for kind in [ReportEntry.Kind.fazekas, .gca, .koedam, .mta] { reports.remove(kind, study: study) }
        for entry in given.entries { record(entry, study: study) }
        refreshPanel()
    }

    private func scalesDone(_ given: VisualScales, study: String?, window: NSWindow?) {
        let entries = given.entries
        keepScales(given, study: study)
        let sentences = entries.map { $0.sentence(for: clinic) }.joined(separator: "\n")
        var notes: [String] = []
        if !given.incomplete.isEmpty { notes.append("Falta a nota de um lado: " + given.incomplete.joined(separator: ", ") + ".") }
        if entries.contains(where: { $0.kind == .mta }) { notes.append(MTAScore.ageNote) }
        if study == nil, !entries.isEmpty { notes.append(ReportCommands.notRecordedNote) }
        guard !entries.isEmpty || !notes.isEmpty else { return }
        presenter?.show(MeasureOutcome(title: "Escalas visuais", text: ([sentences] + notes).filter { !$0.isEmpty }.joined(separator: "\n"),
                                       copyText: sentences), in: window)
    }

    /// O exame do painel das escalas ou do ASPECTS não é mais o que se lê. As notas dadas já estão no texto dele.
    private func closeTools() {
        toolStudy = nil
        presenter?.closeTools()
    }

    // MARK: texto

    func copyFindings(_ viewer: IsiXViewer?, _ window: NSWindow?) {
        // O exame da série aberta; sem série aberta (ou sem exame identificado), o último exame medido.
        let target = ReportCommands.textStudy(viewer: viewer, store: reports)
        let outcome = ReportCommands.outcome(study: target.study, store: reports, database: try? context?.database(),
                                             note: target.note, style: clinic)
        if let study = target.study, outcome.copied != nil { uncopied.remove(study) }
        presenter?.show(outcome, in: window)
    }

    /// O exame em que a lista ou a imagem da frente está.
    private func targetStudy(_ viewer: IsiXViewer?, _ database: IsiXDatabase) throws -> String {
        try ProtocolCommands.targetStudyUID(viewer: viewer, database: database, listFirst: desk?.isDatabaseInFront ?? false)
    }

    func copyTechnique(_ viewer: IsiXViewer?, _ window: NSWindow?) throws {
        guard let database = try context?.database() else { return }
        let study = try targetStudy(viewer, database)
        guard let lines = try techniqueLines(of: study, database: database) else {
            throw PluginFailure("Este exame não é de ressonância nem de tomografia.")
        }
        presenter?.show(MeasureOutcome(title: "Técnica e exame anterior",
                                       text: [lines.block(for: clinic), lines.doubt, priorNote(study)].compactMap { $0 }.joined(separator: "\n\n"),
                                       copyText: lines.block(for: clinic)), in: window)
    }

    /// Onde o exame anterior foi procurado.
    private func priorNote(_ study: String) -> String {
        if let remote = remotePrior(of: study) {
            let date = CompareCommand.dateText(remote.info.date)
            return isComing(remote) ? "Um exame anterior mais recente,\(date), está vindo do PACS: repita N T quando ele chegar."
                : "No PACS há um exame anterior mais recente,\(date): U traz."
        }
        return priors?.isAnswered(study) == true ? "Exame anterior procurado neste Mac e no PACS." : "Exame anterior procurado só neste Mac, não no PACS."
    }

    /// As linhas de técnica e de exame anterior, guardadas até o exame receber mais imagens.
    private func techniqueLines(of study: String, database: IsiXDatabase) throws -> TechniqueLines? {
        if let known = techniqueCache[study] { return known }
        let lines = try TechniqueLines(study: study, database: database)
        techniqueCache[study] = lines
        return lines
    }

    // MARK: exames

    func nextSeries(_ viewer: IsiXViewer?, _ window: NSWindow?) throws {
        guard let context, let autoOpen else { return }
        let study = try targetStudy(viewer, try context.database())
        levelTask?.cancel()
        planes?.stop()
        pairShown = nil
        autoOpen.leaveAlone(study)
        // O link do PACS fechou este exame, que voltou só em parte para a comparação: antes de séries novas, ele volta inteiro.
        if let rest = memory.takeRest(of: study), bring(rest, of: study) {
            tile(study, focus: place(of: viewer)?.series)
            noteFront(isCertain: true)
            presenter?.show(MeasureOutcome(title: "Todas as janelas", text: "O exame voltou como estava. K de novo abre as outras séries.",
                                           copyText: ""), in: nil)
            return
        }
        let exam = try autoOpen.quietly {
            try ProtocolCommands.apply(context: context, studyUID: study, seen: tracker.seenSeries(of: study),
                                       store: settingsInUse, swap: autoOpen.swap, turn: autoOpen.turn)
        }
        var outcome = exam.outcome
        tile(study, focus: exam.focus)
        startAtMidline(study, exam)
        if !otherPatients(than: study).isEmpty { outcome.text += " Há outro paciente na tela: J fecha." }
        presenter?.show(outcome, in: nil)
    }

    /// Janelas lado a lado, cada série do exame no lugar de sempre.
    private func tile(_ study: String, focus: String? = nil) {
        let order = (try? context?.database()).flatMap { try? ProtocolCommands.order(of: study, database: $0, store: settingsInUse) } ?? []
        desk?.tile(focus: focus.map { SeriesPlace(study: study, series: $0) }, order: order)
    }

    /// Os próximos exames deste tipo abrem com as séries que estão na tela, cada uma no lugar em que está.
    func saveArrangement(_ viewer: IsiXViewer?, _ window: NSWindow?) throws {
        guard let context, let store = settingsInUse, let desk else { return }
        guard pairShown == nil else { throw PluginFailure("Volte da comparação (U) antes de guardar a arrumação.") }
        let database = try context.database(), study = try targetStudy(viewer, database)
        let outcome = try ProtocolCommands.saveArrangement(of: study, onScreen: desk.placesInReadingOrder.filter { $0.study == study }.map(\.series),
                                                           database: database, store: store)
        tile(study)
        presenter?.show(outcome, in: nil)
    }

    /// As séries sagitais do exame arrumado, e as de outro aberto ao lado dele, começam no corte do meio: o primeiro costuma ser só ar,
    /// e a leitura começa pela linha média. Só vale depois que a série termina de carregar, e uma vez por série. `isKept`: ela já está
    /// onde se lia em outra janela.
    private func startAtMidline(_ viewer: IsiXViewer, _ place: SeriesPlace, isKept: Bool = false) {
        guard arrangedStudies.contains(place.study) || !arrangedStudies.isDisjoint(with: memory.studies), tracker.seenSeries(of: place.study).contains(place.series),
              startedAtMidline.insert(place).inserted, let count = try? viewer.series().sliceCount, count > 4,
              // Mostrada da direita para a esquerda, a série começa no último índice. Em um exame que acaba de abrir, a que toma a janela do
              // localizador fica na altura da imagem dele, e as outras a acompanham. O plano é o do meio: nas reformatações da GE, a primeira
              // imagem é uma referência em outro plano.
              let slice = try? viewer.currentPosition().slice, slice == 0 || slice == count - 1 || !isKept && openedAtStart.contains(place),
              let geometry = try? viewer.geometry(slice: count / 2),
              ImagePlane.of(row: Vec3(geometry.rowDirection), column: Vec3(geometry.columnDirection)) == .sagittal else { return }
        try? viewer.setCurrentSlice(count / 2)
        // As que ainda estão carregando vão para junto desta.
        keeper?.settle([viewer])
    }

    private func startAtMidline(_ study: String, _ exam: ArrangedExam? = nil) {
        arrangedStudies.insert(study)
        openedAtStart.formUnion((exam?.atStart ?? []).map { SeriesPlace(study: study, series: $0) })
        let viewers = ((try? context?.openViewers()) ?? []).filter { place(of: $0)?.study == study }
        for viewer in viewers {
            if let place = place(of: viewer) { startAtMidline(viewer, place) }
        }
        // As que ainda estão carregando não dizem onde a leitura começa: têm a vez quando terminam.
        let seen = tracker.seenSeries(of: study)
        keeper?.settle(viewers.filter { place(of: $0).map { seen.contains($0.series) } ?? false })
    }

    /// O exame aberto foi arrumado sozinho (`exam`) ou acabou de chegar com a leitura já começada (`nil`).
    func arranged(study: String, exam: ArrangedExam?) {
        if let exam {
            tile(study, focus: exam.focus)
            startAtMidline(study, exam)
        }
        lastArranged = (study, exam)
        tellArranged()
        noteFront(isCertain: true)
        refreshPanel()
    }

    /// O aviso do último exame arrumado. As janelas falam por si: ele só diz o que não dá para ver nelas.
    private func tellArranged() {
        guard let (study, exam) = lastArranged else { return }
        var notes = [comparisonNote(study)]
        if let exam {
            notes += [exam.missingText, exam.partsText, otherPatients(than: study).isEmpty ? "" : "Há outro paciente na tela: J fecha."]
        } else {
            let left = missedSeries(of: study).count
            notes.insert(left == 0 ? "" : "Chegaram todas as séries; \(left) por abrir. K abre.", at: 0)
        }
        notes.removeAll(where: \.isEmpty)
        guard !notes.isEmpty else { return }
        tell(MeasureOutcome(title: exam?.title ?? "Exame completo", text: notes.joined(separator: "\n"), copyText: ""), about: study)
    }

    /// O exame ficou como o IsiX o abriu (uma série só, ou várias janelas): resta dizer com que dá para comparar.
    func leftAsOpened(_ study: String) {
        // O joelho não tem linha média.
        let window = ((try? context?.openViewers()) ?? []).first { place(of: $0)?.study == study }
        if let window, !regions(of: window).isEmpty { startAtMidline(study) }
        let note = comparisonNote(study)
        if !note.isEmpty { tell(MeasureOutcome(title: "Exame anterior", text: note, copyText: ""), about: study) }
    }

    /// Chegaram mais séries de um exame já arrumado: as que mostram algo novo e não estão na tela.
    func grew(_ study: String, with series: Set<String>) {
        guard isInFront(study) else { return }
        let new = missedSeries(of: study).filter { series.contains($0.uid) }
        guard !new.isEmpty else { return }
        let names = new.prefix(5).map { $0.description.isEmpty ? "sem nome" : $0.description }.joined(separator: "; ")
        tell(MeasureOutcome(title: "Chegaram mais séries", text: "\(names)\(new.count > 5 ? " e mais \(new.count - 5)" : ""). K abre.", copyText: ""),
             about: study)
    }

    /// Chegaram mais imagens de um exame já concluído. Ele não volta sozinho para a tela, mas quem laudou precisa saber.
    func arrivedLate(_ study: String) -> Bool {
        guard finished.contains(study) else { return false }
        PluginLog.note("chegaram mais imagens de um exame já concluído")
        noticeStudy = nil
        presenter?.show(MeasureOutcome(title: "Exame já concluído", text: "Chegaram mais imagens de \(owner(of: study)). Abra-o pela lista para conferir.",
                                       copyText: ""), in: nil)
        return true
    }

    /// Na frente está o exame de outro paciente.
    func isBehindAnotherPatient(_ study: String) -> Bool {
        guard let front = ReportCommands.study(of: frontExamViewer), front != study else { return false }
        return !patient(of: front).isSame(as: patient(of: study))
    }

    /// Com que exame dá para comparar este.
    private func comparisonNote(_ study: String) -> String {
        let sides = try? sides(of: study)
        if let remote = remotePrior(of: study), sides.map({ $0.current.uid == study }) ?? true {
            let date = CompareCommand.dateText(remote.info.date)
            guard isComing(remote) else { return "Exame anterior\(date) no PACS: U traz e compara." }
            return "Exame anterior\(date) vindo do PACS: \(priors?.isQuiet(remote) == true ? "U compara" : "entra ao lado quando chegar")."
        }
        guard let sides else { return "" }
        return sides.current.uid == study ? "Exame anterior\(CompareCommand.dateText(sides.prior.date)): U compara."
            : "Há um exame mais novo, \(CompareCommand.dateText(sides.current.date).dropFirst()): U põe os dois lado a lado."
    }

    /// Um exame que não está na tela terminou de chegar: se é o anterior do que se lê, vale dizer.
    func arrivedAside(_ study: String) {
        let asked = priors?.arrived(study)
        if let pair = pairShown {
            // Enquanto ele vinha, o usuário comparou com um mais antigo.
            guard asked?.study == pair.current.study else { return }
            return tell(MeasureOutcome(title: "Chegou o exame anterior", text: "É mais recente que o da tela. U volta ao exame inteiro, e U de novo "
                + "compara com ele.", copyText: ""), about: pair.current.study)
        }
        guard let viewer = frontExamViewer, let front = ReportCommands.study(of: viewer), let sides = try? sides(of: front),
              sides.current.uid == front, sides.prior.uid == study else { return }
        if let asked, asked.study == front, !asked.isQuiet {
            // U pediu este exame: ele entra ao lado da série que se lê agora.
            do { return try putSideBySide(viewer, sides, nil, isAsked: true) } catch {
                PluginLog.note("exame anterior que chegou, sem comparação: \(Self.describe(error))")
            }
        }
        tell(MeasureOutcome(title: "Chegou o exame anterior", text: "É\(CompareCommand.dateText(sides.prior.date)): U compara.", copyText: ""), about: front)
    }

    /// Um aviso que ninguém pediu, sobre um exame: some se o exame sair da tela.
    func tell(_ outcome: MeasureOutcome, about study: String) {
        presenter?.show(outcome, in: nil)
        noticeStudy = study
    }

    /// As séries de imagem do exame que ainda não passaram pela tela.
    func unseenSeries(of study: String) -> [SeriesInfo] {
        guard let context, let database = try? context.database(),
              let all = try? HeaderReader.series(inStudy: study, database: database) else { return [] }
        let seen = tracker.seenSeries(of: study).union(ProtocolCommands.openSeriesUIDs(context))
        return ProtocolCommands.unopened(all, open: seen)
    }

    /// Das não abertas, as que mostram algo ainda não visto: o que vale a pena avisar.
    func missedSeries(of study: String) -> [SeriesInfo] {
        guard !unseenSeries(of: study).isEmpty, let context, let database = try? context.database(),
              let all = try? HeaderReader.series(inStudy: study, database: database) else { return [] }
        return ProtocolCommands.missed(all, seen: tracker.seenSeries(of: study).union(ProtocolCommands.openSeriesUIDs(context)))
    }

    func place(of viewer: IsiXViewer?) -> SeriesPlace? {
        guard let viewer, viewer.isOpen, let summary = try? viewer.series(), let study = summary.studyInstanceUID,
              let series = summary.seriesInstanceUID else { return nil }
        return SeriesPlace(study: study, series: series)
    }

    // MARK: comparação

    func compare(_ viewer: IsiXViewer?, _ window: NSWindow?) throws {
        guard let front = viewer, front.isOpen else { throw PluginFailure("Abra a série que você quer comparar e repita o comando.") }
        // O que se lê em um MPR. Visto antes de encerrar a comparação, que traz as séries para a frente dele.
        var reading: (viewer: IsiXViewer, planes: IsiXMPRWindow?)?
        if let pair = pairShown {
            if joinPlanes(pair, from: front) { return }
            planes?.stop()
            // O MPR na frente é de uma série que não está no par: é ela que se quer comparar, e um U só basta.
            let under = underCross(front)
            if let asked = under.planes, planes?.contains(asked.id) != true, ![pair.viewer, pair.priorViewer].contains(under.viewer.id) { reading = under }
            endPair(pair, from: front)
            if reading == nil, front.id == pair.viewer || front.id == pair.priorViewer {
                presenter?.show(MeasureOutcome(title: "Todas as janelas", text: "U compara de novo.", copyText: ""), in: nil)
                return
            }
        }
        guard let study = place(of: front)?.study else { throw PluginFailure("Esta janela não está ligada a um exame do banco de dados.") }
        let found = try sides(of: study)
        // O último exame anterior só está no PACS: U o traz, e ele entra ao lado quando chegar.
        if found.map({ $0.current.uid == study }) ?? true, let remote = remotePrior(of: study) {
            if !isComing(remote) || priors?.isQuiet(remote) == true { return fetch(remote, for: study, here: found?.prior) }
            guard found != nil else {
                throw PluginFailure("O exame anterior ainda está chegando do PACS. Ele entra ao lado quando terminar.")
            }
        }
        guard let sides = found else {
            guard priors?.isAnswered(study) != true else { throw PluginFailure(Self.noPriorAnywhere) }
            return try searchPrior(of: study)
        }
        do {
            try putSideBySide(front, sides, window, isAsked: true, reading: reading)
        } catch where [sides.current.uid, sides.prior.uid].contains(where: { autoOpen?.isArriving($0) == true }) {
            throw PluginFailure("O outro exame ainda está chegando do PACS. Espere alguns segundos e repita o comando.")
        }
    }

    /// Com o MPR na frente, o que se lê é o ponto em que a cruz está: vale a série de onde ele veio, no corte que passa por ali.
    func underCross(_ front: IsiXViewer) -> (viewer: IsiXViewer, planes: IsiXMPRWindow?) {
        guard desk?.isReconstructionInFront == true, let context, let study = ReportCommands.study(of: front) else { return (front, nil) }
        let scenes = ((try? context.mprWindows()) ?? []).compactMap { window in (try? window.snapshot()).map { (window: window, shown: $0) } }
            .filter { $0.shown.kind != .curved }
        // Com mais de um MPR do exame aberto, vale o que está na frente.
        let inFront = desk?.sourceInFront
        func rank(_ id: IsiXViewerID) -> Int {
            if inFront != nil, (try? context.viewer(withID: id)).flatMap({ place(of: $0) }) == inFront { return 0 }
            return id == front.id ? 1 : 2
        }
        for scene in (0...2).flatMap({ one in scenes.filter { rank($0.shown.source) == one } }) {
            guard let source = try? context.viewer(withID: scene.shown.source), source.isOpen, ReportCommands.study(of: source) == study else { continue }
            if let cross = scene.shown.cross, let planes = SlicePlanes(of: source), let direction = planes.direction,
               let slice = planes.slice(through: Vec3(cross), like: direction) { try? source.setCurrentSlice(slice) }
            return (source, scene.window)
        }
        return (front, nil)
    }

    static let noPriorAnywhere = "Não há exame anterior deste paciente, da mesma modalidade e região, nem neste Mac nem no PACS."
    static let noPriorHere = "Não há exame anterior deste paciente, da mesma modalidade e região, neste Mac"

    /// O exame anterior que está no PACS e ainda não chegou inteiro a este Mac.
    private func remotePrior(of study: String) -> RemoteStudy? {
        guard let remote = priors?.prior(of: study) else { return nil }
        let here = (try? context?.database().study(withInstanceUID: remote.info.uid)) ?? nil
        return here != nil && autoOpen?.isArriving(remote.info.uid) != true ? nil : remote
    }

    /// Já foi pedido ao PACS, por U ou pela opção do painel, ou está chegando.
    private func isComing(_ remote: RemoteStudy) -> Bool { priors?.isRequested(remote) == true || autoOpen?.isArriving(remote.info.uid) == true }

    /// Pergunta ao PACS pelo exame anterior e, se ele existe, o traz.
    private func searchPrior(of study: String) throws {
        let isAsking = priors?.search(study) { [weak self] answer in
            guard let self, self.studiesOnScreen().contains(study) else { return }
            switch answer {
            case .found(let remote): self.fetch(remote, for: study, here: nil)
            // Com outro paciente na frente, o aviso pareceria falar dele. De volta ao exame, U responde na hora.
            case .nothing where self.isInFront(study): self.problem(Self.noPriorAnywhere)
            case .silent where self.isInFront(study):
                self.problem(Self.noPriorHere + ", e o PACS não respondeu. Traga o exame anterior pelo sistema do hospital.")
            case .nothing, .silent: break
            }
        }
        guard isAsking == true else { throw PluginFailure(Self.noPriorHere + ". Traga o exame anterior do PACS e repita o comando.") }
        presenter?.show(MeasureOutcome(title: "Exame anterior", text: "Não está neste Mac. Procurando no PACS…", copyText: ""), in: nil)
    }

    private func problem(_ text: String) {
        presenter?.show(MeasureOutcome(title: "Exame anterior", text: text, style: .problem), in: nil)
    }

    /// Pede ao PACS o exame anterior, se ele já não está vindo. `here`: um mais antigo, que já está neste Mac. `isQuiet`: ninguém
    /// apertou U; ele só fica à mão.
    private func fetch(_ remote: RemoteStudy, for study: String, here: StudyInfo?, isQuiet: Bool = false) {
        if !isComing(remote) {
            autoOpen?.expectAside(remote.info.uid)
            desk?.retrieve(remote.info.uid, from: remote.server)
        }
        priors?.requested(remote, for: study, isQuiet: isQuiet)
        guard !isQuiet, isInFront(study) else { return }
        let name = ExamName.text(description: remote.info.description, modalities: remote.info.modalities)
        var text = "\(name)\(CompareCommand.dateText(remote.info.date)), do PACS. Entra ao lado quando chegar; pode seguir lendo."
        if let here { text += " U de novo compara com o\(CompareCommand.dateText(here.date)), que já está neste Mac." }
        tell(MeasureOutcome(title: "Buscando o exame anterior", text: text, copyText: ""), about: study)
    }

    /// O exame da tela veio do PACS agora: já pergunta pelo anterior dele, uma vez. Com a opção do painel ligada, pergunta por
    /// qualquer exame aberto e traz o que achar.
    private func searchPriorQuietly(_ study: String) {
        let brings = settingsInUse?.bool(forKey: Self.fetchPriorKey) == true
        guard pairShown == nil, brings || received.contains(study), let priors, !priors.asked.contains(study),
              studiesOnScreen().contains(study) else { return }
        priors.search(study) { [weak self] answer in
            guard let self, case .found(let remote) = answer, self.isInFront(study) else { return }
            if brings { self.fetch(remote, for: study, here: nil, isQuiet: true) }
            if let pair = self.pairShown {
                // U veio antes da resposta. Se o mais recente já está vindo, quem conta é o aviso da chegada dele.
                guard !brings, pair.current.study == study, pair.prior.study != remote.info.uid else { return }
                self.tell(MeasureOutcome(title: "Exame anterior", text: "Há um mais recente no PACS,\(CompareCommand.dateText(remote.info.date)). U volta ao "
                    + "exame inteiro, e U de novo o traz.", copyText: ""), about: study)
            } else if self.lastArranged?.study == study {
                self.tellArranged()
            } else if self.autoOpen?.isEnabled != true || self.autoOpen?.isArriving(study) != true {
                self.tell(MeasureOutcome(title: "Exame anterior", text: self.comparisonNote(study), copyText: ""), about: study)
            }
            // Senão, quem conta é o aviso da arrumação, que vem quando o exame acabar de chegar.
        }
    }

    /// O exame da frente e o outro a comparar com ele: um que já está na tela, o que saiu dela para este entrar ou o último anterior.
    private func sides(of front: String) throws -> (current: StudyInfo, prior: StudyInfo)? {
        guard let database = try context?.database() else { return nil }
        let reading = studiesOnScreen().union(memory.replaced(by: front)).subtracting([front])
        return try CompareCommand.sides(front: front, reading: reading, database: database)
    }

    /// Põe os dois exames lado a lado, o mais novo à esquerda. Sem `isAsked`, a série da frente é a primeira do exame, que
    /// ninguém escolheu.
    private func putSideBySide(_ shown: IsiXViewer, _ sides: (current: StudyInfo, prior: StudyInfo), _ window: NSWindow?, isAsked: Bool,
                              reading: (viewer: IsiXViewer, planes: IsiXMPRWindow?)? = nil) throws {
        let (front, asked) = reading ?? (isAsked ? underCross(shown) : (shown, nil))
        guard let context, let autoOpen, let place = place(of: front) else { return }
        let database = try context.database(), onScreen = studiesOnScreen(), left = memory.gone(sides.current.uid)
        // Com um dos exames ainda chegando do PACS, a série que falta pode estar por vir.
        let others = [sides.current.uid, sides.prior.uid].contains(where: autoOpen.isArriving) ? nil
            : (try? ProtocolCommands.order(of: place.study, database: database, store: settingsInUse)) ?? []
        let wanted = asked.flatMap { planeInView($0, of: place) }, isFromPlanes = wanted != nil, usual = Result {
            sides.current.uid == place.study
                ? try CompareCommand.plan(for: place, at: CompareCommand.height(shownIn: front), inPrior: sides.prior.uid, orElse: others, database: database)
                : try CompareCommand.plan(prior: place, at: CompareCommand.height(shownIn: front), inCurrent: sides.current.uid, reading: left?.focus, isAsked: isAsked,
                                          isArriving: autoOpen.isArriving(sides.prior.uid), database: database)
        }
        var besidePlanes: CompareCommand.Plan?
        if let wanted, others != nil, sides.current.uid == place.study, isHead(front) {
            let now = try? usual.get()
            besidePlanes = (try? CompareCommand.volume(for: place, inPrior: sides.prior.uid, insteadOf: now, database: database))
                ?? (try? CompareCommand.slices(for: place, inPrior: sides.prior.uid, insteadOf: now, like: wanted, database: database))
        }
        let plan = try besidePlanes ?? usual.get()
        // O exame que se lia e que saiu da tela para o antigo entrar: volta agora em uma janela e, depois do par, inteiro.
        let returned = left.flatMap { memory.replaced(by: place.study).contains($0.study) && !onScreen.contains($0.study) ? $0 : nil }
        desk?.keepLayout()
        autoOpen.leaveAlone(sides.current.uid)
        autoOpen.leaveAlone(sides.prior.uid)
        let current = try show(plan.current, at: returned?.windows.first { $0.place == plan.current }?.slice)
        if let returned { memory.bringsPart(of: returned) }
        let prior = try show(plan.prior)
        PluginLog.note("comparação: \(returned == nil ? "série equivalente do outro exame aberta" : "o exame que se lia voltou à tela")")
        desk?.pair(plan.current, with: plan.prior)
        let closes = returned != nil ? sides.prior.uid : [sides.prior.uid, sides.current.uid].first { !onScreen.contains($0) }
        if let closes { memory.openedAside(closes) }
        pairShown = ShownPair(viewer: current.id, priorViewer: prior.id, current: plan.current, prior: plan.prior, closes: closes,
                              isWaiting: !plan.isMatched)
        askedFrom = isFromPlanes ? asked : nil
        roles = (prior: plan.prior.study, current: plan.current.study)
        memory.focus(on: current.id, reading: plan.current.study, at: now(), isCertain: true)
        guard plan.isMatched else {
            return tell(MeasureOutcome(title: "O exame anterior está chegando", text: "A série equivalente entra ao lado quando ele terminar de "
                + "chegar. U volta ao exame inteiro.", copyText: ""), about: plan.current.study)
        }
        level(plan, window, isFirst: true)
    }

    /// Um exame do par terminou de chegar: a série equivalente entra ao lado, ou a que já estava lá é nivelada de novo.
    func completeArrivedPair(_ study: String) -> Bool {
        guard let pair = pairShown, [pair.current.study, pair.prior.study].contains(study) else { return false }
        pairShown?.plans = []
        completePair(changed: pair.isWaiting ? pair.viewer : pair.priorViewer)
        return true
    }

    /// Troca a série desta janela, como a miniatura do IsiX faria.
    func swap(_ place: SeriesPlace, to series: String) -> Bool {
        let id = (try? context?.database()).map { SeriesParts.id(of: series, database: $0) } ?? series
        return desk?.swap(place, to: id) == true
    }

    /// A janela que mostra esta série: a que já mostra, a única do exame, com a série trocada, ou uma nova.
    private func show(_ place: SeriesPlace, at slice: Int? = nil) throws -> IsiXViewer {
        guard let context, let autoOpen else { throw PluginFailure("O IsiX está encerrando o complemento.") }
        let mine = try context.openViewers().filter { !closingViewers.contains($0.id) && self.place(of: $0)?.study == place.study }
        if let shown = mine.first(where: { self.place(of: $0) == place }) { return shown }
        if mine.count == 1, let only = mine.first, let before = self.place(of: only), swap(before, to: place.series) { return only }
        returning[place] = slice
        let opened = try autoOpen.quietly { try SeriesParts.open(place.series, database: try context.database()) }
        // Já, para o par nascer no lugar certo, e de novo quando a série termina de carregar.
        if let slice { try? opened.setCurrentSlice(slice) }
        return opened
    }

    /// O link do PACS fechou o exame que se lia para abrir este, que é anterior a ele: os dois ficam lado a lado. Se o antigo
    /// também acabara de sair da tela, quem o pediu de novo quer vê-lo sozinho. Verdadeiro: o exame não deve mais ser arrumado.
    func joinReplaced(_ study: String) -> Bool {
        // U logo depois de abrir o exame: o par já é a arrumação dele.
        if pairShown != nil { return true }
        let replaced = memory.replaced(by: study)
        guard !replaced.isEmpty, !memory.isRepeat(study),
              let front = try? context?.openViewers().first(where: { place(of: $0)?.study == study }),
              let sides = try? sides(of: study), sides.prior.uid == study, replaced.contains(sides.current.uid) else { return false }
        do {
            try putSideBySide(front, sides, nil, isAsked: false)
            return true
        } catch {
            PluginLog.note("exame anterior aberto pelo link, sem comparação: \(Self.describe(error))")
            return false
        }
    }

    /// Leva o exame anterior ao nível do atual, trava os dois e diz o que está à mostra. `note`: o que mais dizer.
    private func level(_ plan: CompareCommand.Plan, _ window: NSWindow?, isFirst: Bool = false, note: String? = nil) {
        levelTask?.cancel()
        pairShown?.twins = nil
        levelTask = Task { @MainActor [weak self] in
            await self?.pairLoaded(plan)
            guard let self, let context = self.context, let pair = self.pairShown, let current = try? context.viewer(withID: pair.viewer),
                  let prior = try? context.viewer(withID: pair.priorViewer) else { return }
            var spine = SpineShift.Answer.notSpine
            if let database = try? context.database() {
                spine = await CompareCommand.spine(plan.current, at: CompareCommand.height(shownIn: current), inPrior: plan.prior.study, database: database)
            }
            guard !Task.isCancelled, self.pairShown?.prior == plan.prior else { return }
            let (level, twins) = await CompareCommand.align(prior, to: current, spine: spine)
            guard !Task.isCancelled, self.pairShown?.prior == plan.prior else { return }
            if level != .unavailable { self.desk?.lockSeries() }
            self.pairShown?.twins = twins
            let opens = self.askedFrom != nil && plan.instead == nil && spine == .notSpine && self.isHead(current)
            self.presenter?.show(CompareCommand.outcome(plan, level: level, isFirst: isFirst, note: !opens ? note : plan.isSlices ? "Alinhando os dois exames…"
                : "Preparando o MPR dele…"), in: window)
            guard opens else { return }
            if let problem = await self.openPlanes(plan, current, prior), !Task.isCancelled, self.isShowing(plan) {
                // A série do anterior só entrou para o MPR: sem ele, volta a que se compara corte a corte.
                if let usual = plan.usual.first, (try? self.show(usual, inFront: !isFirst, note: problem)) != nil { return }
                // Com a comparação já na tela, as séries dela estão atrás do MPR que se abriu.
                if !isFirst { self.desk?.pair(plan.current, with: plan.prior) }
                self.presenter?.show(CompareCommand.outcome(plan, level: level, isFirst: isFirst, note: problem), in: window)
            }
        }
    }

    // MARK: MPR dos dois exames

    private func isShowing(_ plan: CompareCommand.Plan) -> Bool { pairShown?.current == plan.current && pairShown?.prior == plan.prior }

    /// O crânio não muda de forma de um exame para o outro. O pescoço e a coluna dobram, e ali nenhum encaixe de um corpo só serve.
    private func isHead(_ viewer: IsiXViewer) -> Bool { regions(of: viewer).contains { $0 != .neck && $0 != .spine } }

    /// O plano que enche a janela deste MPR ou, com os três à vista, o axial, que é o maior. `nil` se não é o MPR que se inclina.
    private func planeInView(_ window: IsiXMPRWindow, of place: SeriesPlace) -> ImagePlane? {
        guard let pose = PairedPlanes.pose(window, widths: desk?.screen(of: place)?.widths ?? []) else { return nil }
        return pose.alone.flatMap { ImagePlane.of(row: pose.rows[$0], column: pose.columns[$0]) } ?? .axial
    }

    /// Abre o MPR do outro exame ao lado do que estava na frente, no mesmo ponto e com a mesma inclinação. Devolve o que dizer se não abriu.
    private func openPlanes(_ plan: CompareCommand.Plan, _ current: IsiXViewer, _ prior: IsiXViewer) async -> String? {
        guard let asked = askedFrom, let desk, let source = try? asked.snapshot().source else { return nil }
        askedFrom = nil
        triedPlanes.insert(asked.id)
        // O que estava na frente pode ser o do exame antigo.
        let isFromPrior = source == prior.id, missing = isFromPrior ? current : prior, place = isFromPrior ? plan.current : plan.prior
        // A espessura que o arquivo diz não conta o intervalo entre os cortes, e pode faltar: quem decide é a série aberta.
        let isThick = !isFromPrior && SlicePlanes.volume(of: prior) == nil
        guard let own = await PairedPlanes.volume(of: current), let other = await PairedPlanes.volume(of: prior, isThick: isThick) else {
            return isThick ? "O MPR não ficou ao lado: os cortes dela não mostram da cabeça o bastante para alinhar os dois exames."
                : "O MPR dele não abre: a série não é um volume de cortes finos."
        }
        guard !PairedPlanes.isTilted(isFromPrior ? prior : current) else {
            return "O MPR dele não abriu, porque o que estava aberto não tem a correção da inclinação do gantry. Aperte Y sobre a imagem e responda «Sim» ao IsiX."
        }
        let match = matchVolumes
        let fit = await Task.detached(priority: .userInitiated) { match(own, other) }.value
        guard !Task.isCancelled, isShowing(plan) else { return nil }
        PluginLog.note("MPR dos dois exames: " + (fit.map { "semelhança \(Fmt.number($0.score, decimals: 2)), confirmado em \(Int(($0.agreement * 100).rounded())) %, \(Int($0.move.degrees.rounded())) graus" }
            ?? "sem encaixe"))
        guard let fit, fit.isCertain(isMixed: plan.isMixedT1) else {
            return "O MPR \(isThick ? "não ficou ao lado" : "dele não abriu"): não deu para alinhar os dois exames com segurança."
        }
        if isThick { return pairSlices(plan, asked, prior, fit.move) }
        await closeUncorrected(missing, place)
        guard !Task.isCancelled, isShowing(plan) else { return nil }
        guard desk.openPlanes(of: place), let opened = await planesWindow(of: missing) else {
            return "O IsiX não abriu o MPR dele."
        }
        guard !PairedPlanes.isTilted(missing) else {
            desk.showSeries([plan.current, plan.prior])
            desk.closePlanes(of: place)
            return "O MPR dele não fica aberto sem a correção da inclinação do gantry. Para tentar de novo: U duas vezes, e responda «Sim» ao IsiX."
        }
        guard !Task.isCancelled, isShowing(plan) else { return nil }
        let paired = PairedPlanes(current: .init(window: isFromPrior ? opened : asked, place: plan.current),
                                  prior: .init(window: isFromPrior ? asked : opened, place: plan.prior), move: fit.move, desk: desk)
        desk.pairPlanes(plan.current, with: plan.prior)
        planes = paired
        // Logo que abre, o IsiX ainda pode não ter as câmeras prontas.
        var tries = autoOpenTiming.window > 0 ? 20 : 1
        while !paired.bring(to: asked.id) {
            tries -= 1
            guard tries > 0 else {
                planes = nil
                return "O MPR dele abriu, mas não consegui levá-lo ao mesmo ponto."
            }
            try? await Task.sleep(nanoseconds: 100_000_000)
            guard !Task.isCancelled, planes === paired else { return nil }
        }
        presenter?.show(CompareCommand.planesOutcome(plan), in: nil)
        return nil
    }

    /// O anterior só tem cortes grossos: a série dele fica ao lado do MPR, no corte em que a cruz está, e o MPR se inclina como ela. Devolve o que
    /// dizer se não deu.
    private func pairSlices(_ plan: CompareCommand.Plan, _ window: IsiXMPRWindow, _ prior: IsiXViewer, _ move: RigidMove) -> String? {
        guard let cross = (try? window.snapshot())?.cross, let slices = ThickSlices(of: prior, at: move.apply(Vec3(cross))) else {
            return "O MPR não ficou ao lado: o IsiX não informou onde está a cruz."
        }
        let paired = PairedPlanes(current: .init(window: window, place: plan.current), prior: .init(slices: slices, place: plan.prior), move: move, desk: desk)
        guard paired.arrange() else { return "O MPR não ficou ao lado: ele não está mais aberto." }
        planes = paired
        slices.show()
        paired.bring(to: slices.id)
        presenter?.show(CompareCommand.slicesOutcome(plan, isInside: slices.isInside, isFirst: true), in: nil)
        return nil
    }

    /// Ao lado do MPR, a janela do anterior passou a outra série dele: ela abre no mesmo ponto.
    private func reslice(_ plan: CompareCommand.Plan) {
        levelTask?.cancel()
        levelTask = Task { @MainActor [weak self] in
            await self?.pairLoaded(plan)
            guard let self, !Task.isCancelled, self.isShowing(plan), let planes = self.planes, let id = self.pairShown?.priorViewer,
                  let viewer = try? self.context?.viewer(withID: id) else { return }
            let isSame = self.isSameFrame(planes.prior.place, plan.prior)
            guard isSame, planes.reslice(viewer, plan.prior), planes.arrange(), let slices = planes.prior.slices else {
                planes.stop()
                self.planes = nil
                self.desk?.pair(plan.current, with: plan.prior)
                return self.level(plan, nil)
            }
            self.presenter?.show(CompareCommand.slicesOutcome(plan, isInside: slices.isInside, isFirst: false), in: nil)
        }
    }

    /// Nas duas séries, o mesmo ponto tem as mesmas coordenadas: o paciente não saiu da mesa entre elas.
    private func isSameFrame(_ one: SeriesPlace, _ other: SeriesPlace) -> Bool {
        guard let database = try? context?.database() else { return false }
        func frame(_ place: SeriesPlace) -> String? { HeaderReader.header(ofSeries: place.series, database: database)?.frameOfReference }
        return frame(one) == frame(other)
    }

    /// ⌘→ com o MPR ao lado da série do anterior: a próxima série dele, no mesmo ponto.
    private func stepSlices(_ pair: ShownPair, _ step: Int, _ database: IsiXDatabase) throws {
        let all = try HeaderReader.series(inStudy: pair.prior.study, database: database)
        let frame = all.first { $0.uid == pair.prior.series }?.header?.frameOfReference
        let series = all.filter { $0.imageCount > 1 && SeriesClassifier.classify($0) != .localizer && $0.header?.frameOfReference == frame }
            .sorted { ($0.seriesNumber ?? .max, $0.uid) < ($1.seriesNumber ?? .max, $1.uid) }
        guard series.count > 1 else {
            presenter?.show(MeasureOutcome(title: "Exame anterior", text: "Ele não tem outra série nesta posição.", copyText: ""), in: nil)
            return
        }
        let here = series.firstIndex { $0.uid == pair.prior.series }
        let next = series[here.map { ($0 + step + series.count) % series.count } ?? (step > 0 ? 0 : series.count - 1)]
        guard swap(pair.prior, to: next.uid) else { throw PluginFailure("Não consegui trocar a série. Escolha-a pela miniatura.") }
    }

    /// A comparação já estava na tela quando se abriu o MPR de uma das duas séries: o do outro exame entra ao lado, e é o U seguinte que
    /// desfaz o par.
    func joinPlanes(_ pair: ShownPair, from front: IsiXViewer) -> Bool {
        if let planes, planes.current.place != pair.current || planes.prior.place != pair.prior { self.planes = nil }
        guard planes == nil, !pair.isWaiting, desk?.isReconstructionInFront == true, let context else { return false }
        let (viewer, window) = underCross(front)
        guard let window, !triedPlanes.contains(window.id), let wanted = planeInView(window, of: viewer.id == pair.viewer ? pair.current : pair.prior),
              viewer.id == pair.viewer || viewer.id == pair.priorViewer, isHead(viewer), let database = try? context.database(),
              let plan = try? CompareCommand.plan(for: pair.current, with: pair.prior, database: database) else { return false }
        askedFrom = window
        // A do anterior tem cortes grossos: entra a fina dele ou, sem nenhuma, ela fica ao lado do MPR.
        if viewer.id == pair.viewer, let other = (try? CompareCommand.volume(for: pair.current, inPrior: pair.prior.study, insteadOf: plan, database: database))
            ?? (try? CompareCommand.slices(for: pair.current, inPrior: pair.prior.study, insteadOf: plan, like: wanted, isShown: true, database: database)),
           (try? show(other)) != nil { return true }
        level(plan, nil)
        return true
    }

    /// O MPR que acabou de abrir a partir desta janela, quando o IsiX terminar de montá-lo.
    func planesWindow(of viewer: IsiXViewer) async -> IsiXMPRWindow? {
        for _ in 0..<(autoOpenTiming.window > 0 ? 100 : 1) {
            let found = ((try? context?.mprWindows()) ?? []).first { (try? $0.snapshot().source) == viewer.id && PairedPlanes.pose($0) != nil }
            if let found { return found }
            try? await Task.sleep(nanoseconds: 100_000_000)
            guard !Task.isCancelled else { return nil }
        }
        return nil
    }

    /// O IsiX avisa que um MPR se mexeu ou fechou.
    func planesChanged(_ event: IsiXMPREvent) {
        if case .willClose(let id) = event { planesOrigins[id] = nil }
        guard let paired = planes else { return }
        switch event {
        case .planesChanged(let id): paired.changed(id)
        case .willClose(let id) where paired.contains(id): planes = nil
        default: break
        }
    }

    /// A trava do IsiX mantém uma distância fixa em milímetros entre os dois exames, que só serve para um disco: os blocos de cada um têm
    /// a inclinação que o técnico deu. A cada corte, antes de a trava agir, a distância passa a ser a do bloco em que se está.
    private func followBlocks(_ id: IsiXViewerID, at slice: Int) {
        guard let pair = pairShown, let twins = pair.twins, let desk, id == pair.viewer || id == pair.priorViewer else { return }
        let isCurrent = id == pair.viewer
        guard let twin = (isCurrent ? twins.prior : twins.current)[slice] else { return }
        let isLocked = desk.keepTogether(isCurrent ? pair.current : pair.prior, at: slice, with: isCurrent ? pair.prior : pair.current, at: twin)
        // O usuário soltou a trava para acertar o nível por conta própria: vale o dele.
        if !isLocked { pairShown?.twins = nil }
    }

    /// Espera as duas séries terminarem de carregar: antes disso, o IsiX ainda pode mudar o corte em que elas estão.
    private func pairLoaded(_ plan: CompareCommand.Plan) async {
        guard autoOpenTiming.window > 0 else { return }
        for _ in 0..<30 {
            guard !Task.isCancelled, let pair = pairShown, pair.prior == plan.prior,
                  !memory.shows(pair.current, in: pair.viewer) || !memory.shows(pair.prior, in: pair.priorViewer) else { return }
            try? await Task.sleep(nanoseconds: 100_000_000)
        }
    }

    /// `front`: a janela em que se apertou U.
    private func endPair(_ pair: ShownPair, from front: IsiXViewer) {
        levelTask?.cancel()
        // A janela que fecha passaria a vez à que está atrás dela, que com imagens em dois monitores é outra série.
        let focus = [place(of: front), pair.current, pair.prior].compactMap { $0 }.first { $0.study != pair.closes }
        let slices = [pair.viewer, pair.priorViewer].compactMap { try? context?.viewer(withID: $0)?.currentPosition().slice }
        if slices.count == 2 { PluginLog.note("comparação encerrada nos cortes \(slices[0] + 1) e \(slices[1] + 1)") }
        pairShown = nil
        roles = nil
        let study = pair.current.study, rest = memory.takeRest(of: study)
        if let rest { _ = bring(rest, of: study) }
        if let closes = pair.closes { desk?.close(studies: [closes]) }
        if rest != nil {
            tile(study, focus: pair.current.series)
        } else if desk?.restoreLayout(focus: focus) != true {
            desk?.tile(focus: focus, order: [])
        }
        noteFront(isCertain: true)
    }

    // MARK: exame que volta

    /// Abre de novo as janelas de um exame que saiu da tela, cada uma no corte em que estava. Falso se nenhuma abriu.
    private func bring(_ windows: [ScreenMemory.Shown], of study: String) -> Bool {
        guard let context, let autoOpen, let database = try? context.database() else { return false }
        autoOpen.leaveAlone(study)
        arrangedStudies.insert(study)
        let open = Set(((try? context.openViewers()) ?? []).filter { !closingViewers.contains($0.id) }.compactMap { place(of: $0) })
        var isBack = false
        for item in windows where !open.contains(item.place) {
            returning[item.place] = item.slice
            do {
                let viewer = try autoOpen.quietly { try SeriesParts.open(item.place.series, database: database) }
                if let slice = item.slice { try? viewer.setCurrentSlice(slice) }
                isBack = true
            } catch {
                returning[item.place] = nil
                PluginLog.note("série que não voltou à tela: \(Self.describe(error))")
            }
        }
        return isBack
    }

    /// Z: o último exame que saiu da tela volta como estava, e o que está nela sai. Z de novo desfaz a troca.
    func reopen(_ window: NSWindow?) throws {
        guard let database = try context?.database() else { return }
        guard let exam = memory.latest(where: { ((try? database.study(withInstanceUID: $0)) ?? nil) != nil }) else {
            throw PluginFailure("Nenhum outro exame saiu da tela desde que o IsiX foi aberto.")
        }
        let here = studiesOnScreen().subtracting([exam.study])
        levelTask?.cancel()
        pairShown = nil
        // O que está na tela sai antes: com os dois exames abertos, o IsiX leva o triplo do tempo para abrir cada janela.
        if !here.isEmpty { desk?.close(studies: here) }
        guard bring(exam.windows, of: exam.study) else {
            bringBack(here)
            throw PluginFailure("O IsiX não conseguiu abrir de novo as séries do exame.")
        }
        tile(exam.study, focus: exam.focus?.series)
        noteFront(isCertain: true)
        PluginLog.note("exame de volta: \(exam.windows.count) janela(s)")
        presenter?.show(MeasureOutcome(title: "Exame de volta", text: (ReportCommands.examLabel(exam.study, database: database) ?? "O último que saiu da tela")
            + "." + (here.isEmpty ? "" : " Repita para voltar ao outro."), copyText: ""), in: nil)
    }

    /// Os exames que acabaram de sair da tela voltam como estavam: o que entraria no lugar deles não abriu.
    private func bringBack(_ studies: Set<String>) {
        for study in studies {
            if let left = memory.gone(study), bring(left.windows, of: study) { tile(study, focus: left.focus?.series) }
        }
    }

    /// Anota em que janela o usuário está, para o exame voltar nela. Quando o IsiX fecha tudo, já é tarde para perguntar.
    func noteFront(_ given: IsiXViewer? = nil, isCertain: Bool) {
        guard let front = given ?? (try? context?.frontmostViewer()) else { return }
        memory.focus(on: front.id, reading: ReportCommands.study(of: examViewer(front)), at: now(), isCertain: isCertain)
    }

    /// Uma janela mostrou outra série enquanto o par está na tela.
    private func followPair(_ id: IsiXViewerID, _ place: SeriesPlace) {
        guard let pair = pairShown else { return }
        switch id {
        case pair.viewer where place.study == pair.current.study:
            // Miniatura trocada à esquerda: a equivalente do anterior vai para o lado.
            guard place != pair.current else { return }
            pairShown?.current = place
        case pair.priorViewer where place.study == pair.prior.study:
            // O usuário escolheu outra série do anterior.
            guard place != pair.prior else { return }
            pairShown?.prior = place
            pairShown?.isWaiting = false
        default:
            // Abriu outra coisa: o par acabou.
            pairShown = nil
            return
        }
        pairShown?.twins = nil
        levelTask?.cancel()
        // Passar depressa por várias séries só leva a última.
        soon { [weak self] in
            guard let self, let now = self.pairShown, (id == now.viewer ? now.current : now.prior) == place else { return }
            self.completePair(changed: id)
        }
    }

    private func completePair(changed id: IsiXViewerID) {
        guard let context, let pair = pairShown else { return }
        do {
            let database = try context.database()
            guard id == pair.viewer else {
                let plan = try CompareCommand.plan(for: pair.current, with: pair.prior, database: database)
                return planes?.prior.slices != nil && desk?.showsPlanes(of: pair.current) == true ? reslice(plan) : level(plan, nil)
            }
            let height = (try? context.viewer(withID: pair.viewer)).flatMap(CompareCommand.height)
            let isArriving = [pair.current.study, pair.prior.study].contains { autoOpen?.isArriving($0) == true }
            try show(try CompareCommand.plan(for: pair.current, at: height, inPrior: pair.prior.study, orElse: isArriving ? nil : [], database: database))
        } catch {
            presenter?.show(.problem("Exame anterior", Self.describe(error) + " À direita continua a série de antes."), in: nil)
        }
    }

    /// ⌘→ e ⌘← no par: a próxima série que existe nos dois exames, nas duas janelas.
    func stepPair(_ step: Int) {
        guard let context, let pair = pairShown else { return }
        do {
            if planes?.prior.slices != nil, desk?.showsPlanes(of: pair.current) == true { return try stepSlices(pair, step, try context.database()) }
            let plans = pair.plans.isEmpty
                ? try CompareCommand.plans(current: pair.current.study, prior: pair.prior.study, database: try context.database()) : pair.plans
            pairShown?.plans = plans
            let here = plans.firstIndex { $0.current == pair.current }
            guard !plans.isEmpty, plans.count > 1 || here == nil else {
                presenter?.show(MeasureOutcome(title: "Exame anterior", text: "Só esta série existe nos dois exames.", copyText: ""), in: nil)
                return
            }
            try show(plans[here.map { ($0 + step + plans.count) % plans.count } ?? (step > 0 ? 0 : plans.count - 1)])
        } catch {
            presenter?.show(.problem("Exame anterior", Self.describe(error)), in: nil)
        }
    }

    /// Mostra outro par de séries nas mesmas duas janelas. `inFront`: elas podem estar atrás de um MPR.
    private func show(_ plan: CompareCommand.Plan, inFront: Bool = false, note: String? = nil) throws {
        guard let pair = pairShown else { return }
        // Antes de trocar: o IsiX avisa da série nova durante a troca.
        pairShown?.current = plan.current
        pairShown?.prior = plan.prior
        pairShown?.twins = nil
        let isShown = (plan.current == pair.current || swap(pair.current, to: plan.current.series))
            && (plan.prior == pair.prior || swap(pair.prior, to: plan.prior.series))
        guard isShown else {
            pairShown = pair
            throw PluginFailure("Não consegui trocar a série. Escolha-a pela miniatura.")
        }
        pairShown?.isWaiting = false
        if inFront { desk?.pair(plan.current, with: plan.prior) }
        level(plan, nil, note: note)
    }

    /// Fora do aviso do IsiX que pediu: a janela ainda está sendo montada.
    private func soon(_ action: @escaping @MainActor @Sendable () -> Void) {
        guard autoOpenTiming.window > 0 else { return action() }
        let wait = UInt64(autoOpenTiming.window * 500_000_000)
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: wait)
            action()
        }
    }

    func finish(_ viewer: IsiXViewer?, _ window: NSWindow?) throws {
        guard let study = ReportCommands.study(of: viewer) else {
            throw PluginFailure("O IsiX não informou de que exame é esta janela. Feche-a pelo botão vermelho.")
        }
        let left = missedSeries(of: study)
        let isConfirmed = finishWarning.map { $0.study == study && now().timeIntervalSince($0.at) <= Self.finishConfirmSeconds } ?? false
        // O segundo N X, dado por engano, cai no exame que ficou na tela.
        let isAnother = leftOnScreen.contains(study) && (finishedAt.map { now().timeIntervalSince($0) <= Self.finishAgainSeconds } ?? false)
        if !isConfirmed, !left.isEmpty || isAnother {
            finishWarning = (study, now())
            let names = left.prefix(5).map { $0.description.isEmpty ? "sem nome" : $0.description }.joined(separator: "; ")
            let more = left.count > 5 ? " e mais \(left.count - 5)" : ""
            let missing = left.isEmpty ? "Concluir de novo fecha este também." : "\(names)\(more). K abre; concluir de novo fecha assim mesmo."
            // Com o nome do paciente, o aviso vai direto para a tela, e não como erro, que fica no registro.
            presenter?.show(.problem(left.isEmpty ? "Este é outro exame" : left.count == 1 ? "Falta abrir uma série" : "Faltam abrir \(left.count) séries",
                                     (isAnother ? owner(of: study) + ".\n" : "") + missing), in: window)
            return
        }
        finishWarning = nil
        finishedAt = now()
        // Só o que ainda não foi copiado junto: não troca o que o usuário já levou para o laudo.
        let text = uncopied.contains(study) ? reports.book(for: study)?.text(for: clinic) : nil
        uncopied.remove(study)
        if finished.insert(study).inserted { dayCount?.add() }
        let today = dayCount?.today ?? 0
        let count = today == 1 ? "Hoje: 1 exame." : "Hoje: \(today) exames."
        // O anterior fecha junto; outro exame do dia (a cervical de quem fez encéfalo e cervical) tem laudo próprio e fica.
        let kept = stillToReport(besides: study), closing = samePatient(as: study).subtracting(kept)
        let names = kept.compactMap { ReportCommands.examLabel($0, database: try? context?.database()) }
        let note = kept.isEmpty ? nil : "Continua na tela: " + names.joined(separator: "; ") + "."
        let ahead = nextToReport(after: study, closing: closing)
        let hint = ahead.flatMap { ReportCommands.examLabel($0, database: try? context?.database()) }.map {
            "\(listensEverywhere ? "⌃⌥P" : "No IsiX, Enter") abre o próximo: \($0)."
        }
        presenter?.show(MeasureOutcome(title: "Exame concluído",
                                       text: [text, text == nil ? nil : "", count, note, hint].compactMap { $0 }.joined(separator: "\n"),
                                       copyText: text ?? ""), in: nil)
        memory.conclude(closing)
        leftOnScreen = studiesOnScreen().subtracting(closing)
        desk?.close(studies: closing)
        markDictated(study)
        if let next = kept.first ?? studiesOnScreen().subtracting(closing).min() { tile(next) }
        PluginLog.note("exame concluído, \(today) hoje")
        desk?.returnToPreviousApp(next: ahead)
        // Por trás do programa do laudo, enquanto o usuário cola o texto.
        if let next = kept.first { autoOpen?.studyLeftAlone(next) }
    }

    /// O próximo exame por laudar da lista do IsiX. A linha de baixo não serve: costuma ser o exame antigo do mesmo paciente, ou
    /// um já ditado. Com algum exame ainda na tela, o próximo é ele.
    private func nextToReport(after study: String, closing: Set<String>) -> String? {
        studiesOnScreen().isSubset(of: closing) ? waiting(after: study) : nil
    }

    /// O primeiro exame da lista, a partir de `study`, ainda por laudar e fora da tela.
    private func waiting(after study: String?) -> String? {
        guard let database = try? context?.database() else { return nil }
        let here = studiesOnScreen(), read = study.flatMap { (try? database.study(withInstanceUID: $0)) ?? nil }
        let date = read == nil ? now() : read?.studyDate
        return desk?.nextInList(after: study ?? "") { uid in
            guard !finished.contains(uid), !here.contains(uid), !unopenable.contains(uid), let exam = (try? database.study(withInstanceUID: uid)) ?? nil,
                  exam.state < Self.dictated, ListOrder.mayBeWaiting(exam.studyDate, after: date) else { return false }
            return !CompareCommand.isOld(exam, database: database) && ProtocolCommands.hasImages(uid, database: database)
        }
    }

    /// P: o próximo por laudar, aberto como Enter na lista o abriria. O que está na tela sai sem ser concluído, e Z volta a ele.
    func openNext(_ viewer: IsiXViewer?) throws {
        guard let database = try context?.database() else { return }
        let here = studiesOnScreen()
        guard let next = waiting(after: ReportCommands.study(of: viewer) ?? memory.latest(where: { _ in true })?.study) else {
            throw PluginFailure("Nenhum outro exame por laudar na lista do IsiX.")
        }
        guard let first = ProtocolCommands.firstSeries(try HeaderReader.series(inStudy: next, database: database)) else {
            throw PluginFailure("O próximo exame da lista ainda não tem imagens neste Mac.")
        }
        // Com o nome: o laudo aberto no outro programa pode ser o do paciente que acaba de sair.
        let whose = owner(of: next)
        levelTask?.cancel()
        pairShown = nil
        if !here.isEmpty { desk?.close(studies: here) }
        desk?.releaseKeys()
        do { try SeriesParts.open(first.uid, database: database) } catch {
            PluginLog.note("próximo exame: o IsiX não abriu. \(Self.describe(error))")
            unopenable.insert(next)
            bringBack(here)
            presenter?.show(.problem("Próximo exame", "O IsiX não conseguiu abrir o próximo da lista: \(whose). P passa ao seguinte."), in: nil)
            return
        }
        let left = here.isSubset(of: finished) ? "" : " O que estava na tela ficou por concluir: Z volta a ele."
        presenter?.show(MeasureOutcome(title: "Próximo exame", text: "\(whose).\(left)", copyText: ""), in: nil)
    }

    /// Os outros exames deste paciente que estão na tela e ainda não foram concluídos.
    private func stillToReport(besides study: String) -> [String] {
        guard let database = try? context?.database(), let mine = (try? database.study(withInstanceUID: study)) ?? nil else { return [] }
        let others = samePatient(as: study).subtracting(finished).compactMap { (try? database.study(withInstanceUID: $0)) ?? nil }
        return PriorStudies.pending(besides: CompareCommand.info(mine, database: database),
                                    among: others.filter { $0.state < Self.dictated }.map { CompareCommand.info($0, database: database) })
            .sorted { ($0.date ?? .distantPast, $0.uid) < ($1.date ?? .distantPast, $1.uid) }.map(\.uid)
    }

    /// «Ditado», na coluna Estado da lista de exames: 0 vazio, 1 não lido, 2 revisado, 3 ditado, 4 validado.
    private static let dictated = 3

    /// A lista do IsiX mostra o que já foi concluído, e o que foi aberto e ficou por concluir. Um estado mais adiantado fica.
    private func markDictated(_ study: String) {
        guard let database = try? context?.database(), let exam = (try? database.study(withInstanceUID: study)) ?? nil,
              exam.state < Self.dictated else { return }
        do {
            try database.updateStudy(study, IsiXStudyUpdate(state: Self.dictated))
        } catch {
            PluginLog.note("o estado do exame não foi gravado na lista")
        }
    }

    func closeOthers(_ viewer: IsiXViewer?, _ window: NSWindow?) throws {
        guard let study = ReportCommands.study(of: viewer) else { throw PluginFailure("O IsiX não informou de que exame é esta janela.") }
        let others = otherPatients(than: study)
        guard !others.isEmpty else {
            presenter?.show(MeasureOutcome(title: "Outros pacientes", text: "Só este paciente está na tela.", copyText: ""), in: window)
            return
        }
        desk?.close(studies: others)
        tile(study)
        presenter?.show(MeasureOutcome(title: "Outros pacientes", text: others.count == 1 ? "Fechado o exame do outro paciente."
            : "Fechados \(others.count) exames de outros pacientes.", copyText: ""), in: nil)
    }

    // MARK: pacientes na tela

    /// Quem é o paciente de um exame. Sem identificação, cada exame conta como um paciente.
    private func patient(of study: String) -> PatientIdentity {
        if let known = patientOfStudy[study] { return known }
        let found = (try? context?.database().study(withInstanceUID: study)) ?? nil
        var patient = found.map(PatientIdentity.init) ?? PatientIdentity(id: "")
        if patient.id.isEmpty { patient = PatientIdentity(id: "exame " + study) }
        if found != nil { patientOfStudy[study] = patient }
        return patient
    }

    private func studiesOnScreen() -> Set<String> {
        Set(((try? context?.openViewers()) ?? []).filter { !closingViewers.contains($0.id) }.compactMap { ReportCommands.study(of: $0) }
            .filter { !$0.isEmpty })
    }

    func otherPatients(than study: String) -> Set<String> {
        let mine = patient(of: study)
        return studiesOnScreen().filter { !patient(of: $0).isSame(as: mine) }
    }

    func isInFront(_ study: String) -> Bool { ReportCommands.study(of: frontExamViewer) == study }

    /// De quem é o exame, para mostrar na tela. O nome do paciente nunca é copiado nem vai para o registro.
    func owner(of study: String) -> String {
        let database = try? context?.database(), name = ((try? database?.study(withInstanceUID: study)) ?? nil)?.patientName ?? ""
        return [name, ReportCommands.examLabel(study, database: database) ?? ""].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    /// O aviso de um resultado que chega com outro exame na frente.
    func whereabouts(of study: String) -> String {
        if isInFront(study) { return "" }
        return studiesOnScreen().contains(study) ? "Este exame não está na frente." : "Este exame já saiu da tela: para conferir as imagens, abra-o de novo."
    }

    private func samePatient(as study: String) -> Set<String> {
        let mine = patient(of: study)
        return studiesOnScreen().filter { patient(of: $0).isSame(as: mine) }.union([study])
    }

    // MARK: eventos

    func handle(_ event: IsiXEvent) {
        switch event {
        case .imagesAdded(let added):
            // As linhas do cabeçalho citam o exame anterior: mudam também quando chega outro exame do mesmo paciente.
            let patients = Set(added.images.map(\.studyInstanceUID)).map(patient(of:))
            techniqueCache = techniqueCache.filter { item in !patients.contains { $0.isSame(as: patient(of: item.key)) } }
            let arriving = autoOpen?.arriving(added) ?? []
            if !added.sopInstanceUIDsByCallingAETitle.isEmpty { received.formUnion(arriving) }
            unopenable.subtract(arriving)
            autoOpen?.imagesAdded(added, to: arriving, isComplete: added.isComplete)
            arriving.forEach(searchPriorQuietly)
        case .viewerOpened(let id):
            viewerOpened(id)
        case .viewerWillClose(let id):
            // O IsiX ainda lista a janela por um instante depois deste aviso.
            closingViewers.insert(id)
            keeper?.closed(id)
            if let pair = pairShown, id == pair.viewer || id == pair.priorViewer {
                levelTask?.cancel()
                // O MPR fecha com a série de que veio; ao lado da que fecha, ele fica.
                if id == pair.priorViewer { planes?.stop() }
                pairShown = nil
            }
            if let study = memory.close(id, at: now()) { left(study) }
            levels?.viewerClosed(id)
        case .sliceChanged(let id, let position):
            memory.moved(to: position.slice, in: id)
            followBlocks(id, at: position.slice)
            planes?.scrolled(id)
            if let viewer = try? context?.viewer(withID: id) { keeper?.moved(viewer, to: position.slice) }
            // Quem rola uma série está nela; as outras janelas do exame rolam junto e também avisam.
            if now().timeIntervalSince(frontCheckedAt) >= Self.frontCheckSeconds {
                frontCheckedAt = now()
                noteFront(isCertain: false)
                autoOpen?.scrolled(id, to: position.slice)
            }
            return
        default:
            return
        }
        refreshPanel()
    }

    /// O IsiX avisa toda vez que uma janela carrega uma série, inclusive quando uma miniatura troca a série dela.
    private func viewerOpened(_ id: IsiXViewerID) {
        guard let viewer = try? context?.viewer(withID: id), let place = place(of: viewer) else { return }
        closingViewers.remove(id)
        levels?.viewerOpened(viewer)
        tracker.saw(series: place.series, study: place.study)
        let slice = returning.removeValue(forKey: place)
        if let slice { try? viewer.setCurrentSlice(slice) }
        followPair(id, place)
        let isKept = keeper?.opened(viewer, place, isPlaced: slice != nil) == true
        if slice == nil { startAtMidline(viewer, place, isKept: isKept) }
        let before = memory.show(place, in: id, at: now())
        // A janela passou de uma série a outra: o MPR da que saiu fica aberto, sem dono.
        if before != nil { soon { [weak self] in self?.desk?.closeLostPlanes(of: nil) } }
        if slice != nil || isKept, let shown = try? viewer.currentPosition().slice { memory.moved(to: shown, in: id) }
        guard before != place.study else { return }
        if let before { left(before) }
        let others = memory.studies(besides: id)
        if !others.contains(place.study) { desk?.uncoverReport() }
        let mine = patient(of: place.study)
        if let toolStudy, !patient(of: toolStudy).isSame(as: mine) { closeTools() }
        if others.union(before.map { [$0] } ?? []).contains(where: { patient(of: $0).isSame(as: mine) }) {
            // Outro exame do mesmo paciente, para comparar: o usuário escolhe o que abrir dele.
            autoOpen?.leaveAlone(place.study)
        } else {
            if settingsInUse?.bool(forKey: Self.closePreviousKey) == true { closePrevious(than: place.study) }
            autoOpen?.studyOpened(place.study)
            searchPriorQuietly(place.study)
        }
        if settingsInUse?.bool(forKey: Self.panelOpenKey) == true, presenter?.isPanelVisible == false { openPanel() }
    }

    /// Fecha os outros pacientes, se este exame é mesmo o último que se pediu: um pesado, aberto antes, pode terminar de carregar
    /// depois dele.
    private func closePrevious(than study: String) {
        soon { [weak self] in
            guard let self, self.isInFront(study), case let others = self.otherPatients(than: study), !others.isEmpty else { return }
            self.desk?.close(studies: others)
        }
    }

    private func left(_ study: String) {
        guard !memory.studies.contains(study) else { return }
        if noticeStudy == study {
            noticeStudy = nil
            presenter?.hideNotice()
        }
        if toolStudy == study { closeTools() }
        levels?.left(study)
        keeper?.left(study)
        autoOpen?.studyClosed(study)
        soon { [weak self] in self?.desk?.closeLostPlanes(of: study) }
        // Aberto de novo, o exame é arrumado de novo, e as sagitais voltam a começar no meio.
        arrangedStudies.remove(study)
        startedAtMidline = startedAtMidline.filter { $0.study != study }
        openedAtStart = openedAtStart.filter { $0.study != study }
        if let pair = pairShown, pair.current.study == study || pair.prior.study == study { pairShown = nil }
        if let roles, roles.current == study || roles.prior == study { self.roles = nil }
    }

    // MARK: opções

    func toggleOption(_ id: String, window: NSWindow?) {
        guard let store = settingsInUse, let autoOpen else { return }
        let title: String, text: String
        switch id {
        case Command.autoOpenToggle:
            autoOpen.isEnabled.toggle()
            title = "Arrumar o exame sozinho"
            text = autoOpen.isEnabled ? "Ligado: ao abrir um exame de neuro, as séries do protocolo abrem lado a lado."
                : "Desligado: o exame abre como o IsiX abre. K continua arrumando."
        case Command.digitsToggle:
            router.plainDigits.toggle()
            store.set(router.plainDigits, forKey: Self.digitsKey)
            title = "Números na TC"
            text = router.plainDigits ? "Ligado: 1 a 6 sobre a TC são as janelas de neuro."
                : "Desligado: os números sozinhos voltam ao IsiX. As janelas de neuro ficam em ⌃⌥1 a ⌃⌥6."
        case Self.closePreviousOption:
            let isOn = !(store.bool(forKey: Self.closePreviousKey) ?? false)
            store.set(isOn, forKey: Self.closePreviousKey)
            title = "Fechar o paciente anterior"
            text = isOn ? "Ligado: abrir um exame fecha as janelas dos outros pacientes." : "Desligado: J fecha os outros pacientes."
        case Self.fetchPriorOption:
            let isOn = !(store.bool(forKey: Self.fetchPriorKey) ?? false)
            store.set(isOn, forKey: Self.fetchPriorKey)
            title = "Trazer o exame anterior"
            text = isOn ? "Ligado: ao abrir um exame, o anterior que só está no PACS já vem para este Mac. U compara quando ele chegar."
                : "Desligado: o exame anterior só vem do PACS com U."
        case Self.globalKeysOption:
            let isOn = !listensEverywhere
            store.set(isOn, forKey: Self.globalKeysKey)
            listenEverywhere()
            title = "Teclas com o Laudite na frente"
            text = isOn ? "Ligado: com o cursor no laudo, ⌃⌥ e a letra já valem, sem clicar na imagem. Se uma delas for de outro programa, desligue."
                : "Desligado: ⌃⌥ e a letra só valem com o IsiX na frente."
        default:
            return
        }
        presenter?.show(MeasureOutcome(title: title, text: text, copyText: ""), in: window)
        refreshPanel()
    }

    private var options: [PanelOption] {
        [PanelOption(id: Command.autoOpenToggle, title: "Arrumar o exame sozinho", isOn: autoOpen?.isEnabled ?? false),
         PanelOption(id: Command.digitsToggle, title: "1 a 6: janelas de TC", isOn: router.plainDigits),
         PanelOption(id: Self.closePreviousOption, title: "Fechar o paciente anterior ao abrir outro",
                     isOn: settingsInUse?.bool(forKey: Self.closePreviousKey) ?? false),
         PanelOption(id: Self.fetchPriorOption, title: "Trazer sozinho o exame anterior do PACS",
                     isOn: settingsInUse?.bool(forKey: Self.fetchPriorKey) ?? false),
         PanelOption(id: Self.globalKeysOption, title: "Teclas ⌃⌥ também com o Laudite na frente",
                     isOn: listensEverywhere)]
    }

    private var listensEverywhere: Bool { settingsInUse?.bool(forKey: Self.globalKeysKey) == true }

    /// As teclas ⌃⌥ com o programa do laudo na frente, se o usuário quis.
    func listenEverywhere() {
        let press: @MainActor @Sendable (UInt16) -> Void = { [weak self] code in
            guard let self, let id = GlobalKeys.commands[code] else { return }
            guard self.desk?.isAskingUser != true else { return self.tellIsiXIsWaiting() }
            self.perform(id, viewer: nil, window: nil)
        }
        desk?.captureGlobalKeys(listensEverywhere ? press : nil)
    }

    /// Com um aviso do IsiX à espera de resposta nada se abre nem se arruma, e ele pode estar atrás do navegador ou do programa do laudo.
    /// Se um exame espera por isso, o aviso do NeuroLaudo fica na tela até a resposta.
    func tellIsiXIsWaiting() {
        let isExamWaiting = autoOpen?.isWaitingForAnswer == true
        let next = isExamWaiting ? "O exame abre depois que você responder." : "Responda a ele e aperte a tecla de novo."
        var notice = MeasureOutcome.problem("O IsiX espera uma resposta", "Há um aviso do IsiX na tela. \(next)")
        notice.stays = isExamWaiting
        presenter?.show(notice, in: nil)
    }

    // MARK: painel

    func togglePanel() {
        if presenter?.isPanelVisible == true {
            settingsInUse?.set(false, forKey: Self.panelOpenKey)
            presenter?.hidePanel()
            makeRoomForPanel()
        } else {
            openPanel()
        }
    }

    private func openPanel() {
        settingsInUse?.set(true, forKey: Self.panelOpenKey)
        presenter?.showPanel(panelState(), actions: PanelActions(
            run: { [weak self] in self?.perform($0, viewer: nil, window: nil) },
            copyLine: { [weak self] in self?.copyPanelLine($0) },
            removeLine: { [weak self] in self?.removePanelLine($0) },
            toggle: { [weak self] in self?.toggleOption($0, window: nil) },
            refresh: { [weak self] in self?.refreshPanel() },
            moved: { [weak self] in self?.makeRoomForPanel() },
            closed: { [weak self] in
                self?.settingsInUse?.set(false, forKey: Self.panelOpenKey)
                self?.makeRoomForPanel()
            }))
        makeRoomForPanel()
    }

    /// As imagens ficam ao lado do painel, também enquanto ele espera o próximo exame.
    func makeRoomForPanel() {
        let isWanted = settingsInUse?.bool(forKey: Self.panelOpenKey) == true
        guard let desk else { return }
        // Os MPR dos dois exames, ou o de hoje e a série do anterior, dividem o que sobrar do monitor.
        let front = desk.sourceInFront, paired = planes.flatMap { planes in
            (planes.prior.slices == nil ? front.map { planes.side(of: $0) != nil } : desk.showsPlanes(of: planes.current.place)) == true ? planes : nil
        }
        guard desk.makeRoom(beside: isWanted ? presenter?.panelFrame : nil), !studiesOnScreen().isEmpty else { return }
        desk.behindPlanes {
            if let pair = pairShown { desk.pair(pair.current, with: pair.prior) } else { desk.tile() }
        }
        paired?.arrange()
    }

    /// Atualiza o painel logo depois do que está acontecendo; vários pedidos seguidos viram um.
    func refreshPanel() {
        guard presenter?.isPanelVisible == true, !refreshPending else { return }
        refreshPending = true
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.refreshPending = false
            // Sem exame na tela, o painel só cobriria o programa do laudo: volta com o próximo exame.
            if self.studiesOnScreen().isEmpty { self.presenter?.hidePanel() } else { self.presenter?.updatePanel(self.panelState()) }
        }
    }

    static let techniqueLine = "tecnica"
    static let priorLine = "anterior"

    func panelState() -> PanelState {
        var state = PanelState(clinic: clinic, finishedToday: dayCount?.today ?? 0, options: options)
        guard let context, let study = ReportCommands.study(of: frontExamViewer), let database = try? context.database() else {
            return state
        }
        let found = try? database.study(withInstanceUID: study)
        state.patient = found?.patientName ?? ""
        state.exam = ReportCommands.examLabel(study, database: database) ?? ""
        if let lines = (try? techniqueLines(of: study, database: database)) ?? nil {
            state.lines.append(PanelLine(id: Self.techniqueLine, label: "Técnica", text: lines.technique[clinic] ?? "", warning: lines.doubt))
            state.lines.append(PanelLine(id: Self.priorLine, label: "Exame anterior", text: lines.prior[clinic] ?? "",
                                         warning: remotePrior(of: study).map { remote in
                                             let date = CompareCommand.dateText(remote.info.date)
                                             return isComing(remote) ? "Vindo do PACS: o\(date)." : "No PACS há um\(date): U traz."
                                         }))
        }
        if let book = reports.book(for: study) {
            state.lines += book.ordered.map { entry in
                PanelLine(id: "\(entry.kind.rawValue)-\(entry.number)", label: entry.kind.label, text: book.sentence(entry, for: clinic),
                          warning: entry.warning, isRemovable: true)
            }
        }
        state.unopened = missedSeries(of: study).map(\.description)
        state.otherPatients = otherPatients(than: study).reduce(into: [PatientIdentity]()) { patients, other in
            let who = patient(of: other)
            if !patients.contains(where: { $0.isSame(as: who) }) { patients.append(who) }
        }.count
        return state
    }

    private func copyPanelLine(_ id: String) {
        guard let line = panelState().lines.first(where: { $0.id == id }), !line.text.isEmpty else { return }
        presenter?.copy(line.text)
    }

    /// Tira do texto a frase de uma linha do painel.
    private func removePanelLine(_ id: String) {
        let parts = id.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 2, let kind = ReportEntry.Kind(rawValue: parts[0]),
              let study = ReportCommands.study(of: frontExamViewer) else { return }
        reports.remove(kind, number: parts[1], study: study)
        refreshPanel()
    }
}

/// As duas linhas que todo laudo tem.
struct TechniqueLines: Sendable {
    var technique: [ClinicStyle: String]
    var prior: [ClinicStyle: String]
    /// O que conferir na técnica antes de assinar.
    var doubt: String?

    /// `nil` se o exame não é de RM nem de TC.
    @MainActor init?(study uid: String, database: IsiXDatabase) throws {
        guard let study = try database.study(withInstanceUID: uid),
              let facts = Technique.facts(study: study.studyDescription, series: try HeaderReader.series(inStudy: uid, database: database)) else {
            return nil
        }
        (technique, doubt) = (facts.styled, facts.doubt)
        prior = PriorStudies.line(PriorStudies.mentioned(for: CompareCommand.info(study, database: database),
                                                         among: try CompareCommand.studies(ofPatient: study, database: database)))
    }

    /// As duas linhas juntas, com os títulos que as máscaras do DF Star têm: uma seleção e uma colagem trocam as duas.
    func block(for style: ClinicStyle) -> String {
        let first = technique[style] ?? "", second = prior[style] ?? ""
        switch style {
        case .dfStar: return "TÉCNICA:\n\n\(first)\n\nEXAMES ANTERIORES:\n\n\(second)"
        case .sabin: return first + "\n" + second
        }
    }
}
