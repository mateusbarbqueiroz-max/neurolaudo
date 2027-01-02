//  NeuroLaudo — ponto de entrada do complemento: registra os comandos no IsiX.
//
//  Config/Info.plist aponta para esta classe em NSPrincipalClass, como
//  $(PRODUCT_MODULE_NAME).$(ISIX_PLUGIN_ENTRY_CLASS) = NeuroLaudo.NeuroLaudoPlugin.
//
//  Um comando chega por três caminhos (menu, tecla ou painel) e todos passam por `perform`. O que cada um faz está em
//  DailyCommands.swift.

#if canImport(AppKit)
import AppKit
#endif
import Foundation
import IsiXPluginKit

public final class NeuroLaudoPlugin: IsiXPlugin {
    /// Identificadores dos comandos: o IsiX os distingue por eles, não pelos títulos.
    enum Command {
        static let measure = Palette.measure
        static let evans = "medida-evans"
        static let midline = "medida-linha-media"
        static let callosal = "medida-corpo-caloso"
        static let hematoma = "medida-hematoma"
        static let stenosis = Palette.stenosis
        static let aspects = "medida-aspects"
        static let scales = Palette.scales
        static let reportText = Palette.findings
        static let technique = Palette.technique
        static let clinicToggle = "texto-laudo-clinica"
        static let protocolAuto = Palette.nextSeries
        static let comparePrior = Palette.comparePrior
        static let planes = Palette.planes
        static let finish = Palette.finish
        static let closeOthers = Palette.closeOthers
        static let saveArrangement = Palette.saveArrangement
        static let next = Palette.next
        static let reopen = Palette.reopen
        static let autoOpenToggle = "abrir-ao-chegar"
        static let digitsToggle = "numeros-tc"
        static let seriesNames = "nomes-series"
        static let volumetry = "volumetria"
        static let lesions = "lesoes-flair"
        static let panel = Palette.panel
        static let levels = Palette.levels
        static let about = "sobre"
        static let selfTest = "autoteste"
        static let selfTestMiddle = "autoteste-meio"
        static let selfTestHematoma = "autoteste-hematoma"
    }

    typealias Handler = @MainActor @Sendable (NeuroLaudoPlugin, IsiXViewer?, NSWindow?) throws -> Void

    private(set) var context: IsiXPluginContext?
    /// Trocados pelos testes; criados na ativação se ninguém os definiu.
    var presenter: Presenting?
    var desk: DeskManaging?
    /// Onde ficam as opções. Trocado pelos testes; por padrão, as preferências do IsiX.
    var settings: SettingsStore?
    /// As opções em uso desde a ativação.
    private(set) var settingsInUse: SettingsStore?
    /// A clínica do texto para o laudo (Sabin ou DF Star).
    var clinic: ClinicStyle { settingsInUse.map(ReportCommands.clinic(in:)) ?? .standard }
    /// Esperas da arrumação automática (ver AutoOpen). Os testes usam zero.
    var autoOpenTiming = AutoOpen.Timing()
    private(set) var autoOpen: AutoOpen?
    /// Quem roda a volumetria. Trocado pelos testes; por padrão, o motor instalado no Mac.
    var engine: (any VolumetryEngine)?
    private var volumetryTask: IsiXTask?
    /// As frases para o laudo, por exame, enquanto o IsiX está aberto.
    var reports = ReportStore()
    /// As notas das escalas visuais, por exame, para o painel delas reabrir como ficou.
    var scales: [String: VisualScales] = [:]
    /// O exame do painel das escalas ou do ASPECTS que pode estar aberto.
    var toolStudy: String?
    var tracker = StudyTracker()
    var router = KeyRouter()
    /// Exames com frases que ainda não foram copiadas juntas.
    var uncopied: Set<String> = []
    /// O exame em que "concluir" avisou de séries por abrir, e quando: o segundo pedido conclui.
    var finishWarning: (study: String, at: Date)?
    /// Quando o último exame foi concluído: um segundo N X que chega logo depois, já sem exame na tela, não é um erro.
    var finishedAt: Date?
    /// Os outros exames que estavam na tela quando o último foi concluído.
    var leftOnScreen: Set<String> = []
    /// Exames da lista que o IsiX não conseguiu abrir: P passa por eles até chegarem mais imagens.
    var unopenable: Set<String> = []
    var finished: Set<String> = []
    var dayCount: DayCount?
    var techniqueCache: [String: TechniqueLines] = [:]
    var patientOfStudy: [String: PatientIdentity] = [:]
    /// O exame anterior que está no PACS.
    private(set) var priors: PriorSearch?
    /// Exames que vieram do PACS desde que o IsiX abriu.
    var received: Set<String> = []
    /// O par à mostra, lado a lado, com o exame anterior.
    var pairShown: ShownPair? {
        didSet {
            guard (pairShown == nil) != (oldValue == nil) else { return }
            if pairShown == nil {
                planes = nil
                askedFrom = nil
                triedPlanes = []
            }
            if pairShown == nil { desk?.captureSeriesKeys(nil) } else { desk?.captureSeriesKeys { [weak self] step in self?.stepPair(step) } }
        }
    }
    /// Os MPR dos dois exames do par, lado a lado e andando juntos.
    var planes: PairedPlanes? {
        didSet { if planes == nil, oldValue != nil { desk?.unpairPlanes() } }
    }
    /// O MPR que estava na frente quando se pediu a comparação: o do outro exame entra ao lado dele.
    var askedFrom: IsiXMPRWindow?
    /// Os MPR que já receberam, ou não puderam receber, o do outro exame: neles, U desfaz a comparação.
    var triedPlanes: Set<UUID> = []
    /// Abre o MPR no ponto apontado.
    var planesTask: Task<Void, Never>?
    /// A série em que se apontou, por MPR aberto: é nela que se volta a ler.
    var planesOrigins: [UUID: SeriesPlace] = [:]
    /// O último ponto em que se apertou Y.
    var planesSpot: (place: SeriesPlace, point: Vec3)?
    /// O encaixe dos dois volumes; trocado pelos testes, em que ele demora.
    var matchVolumes: @Sendable (CoarseVolume, CoarseVolume) -> RigidFit? = { RigidMatch.fit(from: $0, to: $1) }
    /// Os exames que U pôs lado a lado, enquanto os dois estiverem na tela e ninguém desfizer: mesmo sem o par, a janela do
    /// antigo que sobrou responde pelo atual, que é o do laudo.
    var roles: (prior: String, current: String)?
    /// Os níveis da coluna, marcados no sagital e escritos nas janelas.
    private(set) var levels: LevelMarker?
    /// Procura o nível do exame anterior, em segundo plano.
    var levelTask: Task<Void, Never>?
    /// O que cada janela mostra e o que saiu da tela.
    var memory = ScreenMemory()
    /// O corte de cada série que está voltando à tela, até ela terminar de carregar.
    var returning: [SeriesPlace: Int] = [:]
    /// Onde cada janela está no paciente, para a próxima série abrir ali.
    var keeper: PlaceKeeper?
    var frontCheckedAt = Date.distantPast
    var refreshPending = false
    /// O exame do aviso que está na tela sem ninguém ter pedido.
    var noticeStudy: String?
    /// Janelas que o IsiX avisou que vão fechar.
    var closingViewers: Set<IsiXViewerID> = []
    /// Exames que o complemento arrumou, e as séries deles que já tiveram o corte inicial decidido.
    var arrangedStudies: Set<String> = []
    /// O último exame arrumado sozinho; sem `exam`, só avisado.
    var lastArranged: (study: String, exam: ArrangedExam?)?
    var startedAtMidline: Set<SeriesPlace> = []
    /// Séries que abriram quando ninguém ainda lia o exame: o corte em que o IsiX as pôs não foi escolha do usuário.
    var openedAtStart: Set<SeriesPlace> = []
    /// A tecla que se trata agora é a repetição de uma que continua apertada? Só o Mac sabe; trocado pelos testes.
    var isRepeatedKey: @MainActor () -> Bool = PresenterFactory.isRepeatedKey
    /// Há quanto tempo a tecla que se trata agora foi apertada; trocado pelos testes.
    var keyAge: @MainActor () -> TimeInterval = PresenterFactory.keyAge
    /// O último comando e quando terminou.
    private var lastRun: (id: String, end: Date)?
    /// A última tecla recebida e se era do complemento.
    private var lastKey: (time: TimeInterval, code: UInt16?, isTaken: Bool)?
    /// O relógio; trocado pelos testes.
    var now: () -> Date = { Date() }

    private var handlers: [String: (title: String, needsViewer: Bool, run: Handler)] = [:]
    private var observations: [IsiXObservation] = []

    public init() {}

    // MARK: ciclo de vida

    public func activate(with context: IsiXPluginContext) throws {
        self.context = context
        if presenter == nil { presenter = PresenterFactory.make() }
        if desk == nil { desk = PresenterFactory.makeDesk() }
        QuickWindows.stopSliding()
        TiltedSlices.follow()
        let store = settings ?? DefaultsStore()
        settingsInUse = store
        router.plainDigits = store.bool(forKey: Self.digitsKey) ?? true
        dayCount = DayCount(store: store, now: { [weak self] in self?.now() ?? Date() })
        let arranger = AutoOpen(store: store, context: context, timing: autoOpenTiming)
        arranger.now = { [weak self] in self?.now() ?? Date() }
        arranger.didArrange = { [weak self] study, exam in self?.arranged(study: study, exam: exam) }
        arranger.swap = { [weak self] place, series in
            self?.keeper?.ignore(place)
            guard let self, self.swap(place, to: series) else { return false }
            self.tracker.forget(series: place.series, study: place.study)
            return true
        }
        arranger.turn = { [weak self] place, series in
            guard let self, let desk = self.desk else { return false }
            guard let series else {
                desk.close(place)
                return true
            }
            return self.swap(place, to: series)
        }
        arranger.takeOver = { [weak self] in self?.joinReplaced($0) ?? false }
        arranger.releaseKeys = { [weak self] in self?.desk?.releaseKeys() }
        arranger.isAskingUser = { [weak self] in self?.desk?.isAskingUser ?? false }
        arranger.isHeldByAlert = { [weak self] isHeld in
            if isHeld { self?.tellIsiXIsWaiting() } else { self?.presenter?.hideNotice() }
        }
        arranger.transfer = { [weak self] in self?.desk?.transfer(of: $0) }
        arranger.fetchesAlone = { [weak self] in self?.desk?.fetchesAlone ?? false }
        arranger.imageScreens = { [weak self] in self?.desk?.imageScreens ?? 1 }
        arranger.leftSelected = { [weak self] study in
            guard let self, let last = self.memory.lastVisit(of: study) else { return [] }
            if let clicked = self.desk?.seriesClickedAt, clicked > last.at { return [] }
            return Set(last.windows.map(\.place.series))
        }
        desk?.watchTransfers { [weak self] in self?.autoOpen?.transferChanged($0) }
        arranger.didArrive = { [weak self] in self?.arrivedAside($0) }
        arranger.didComplete = { [weak self] in self?.completeArrivedPair($0) ?? false }
        arranger.didGrow = { [weak self] in self?.grew($0, with: $1) }
        arranger.didLeaveAsOpened = { [weak self] in self?.leftAsOpened($0) }
        arranger.didArriveLate = { [weak self] in self?.arrivedLate($0) ?? false }
        arranger.isBehind = { [weak self] in self?.isBehindAnotherPatient($0) ?? false }
        autoOpen = arranger
        priors = PriorSearch(context: context, now: { [weak self] in self?.now() ?? Date() })

        let marker = LevelMarker(context: context) { [weak self] in self?.presenter?.draw($0, on: $1, pointSize: $2) }
        marker.firstDisc = { [weak self] in self?.firstDisc(of: $0) ?? .l5s1 }
        marker.finished = { [weak self] in self?.presenter?.show($0, in: nil) }
        levels = marker

        keeper = PlaceKeeper(viewer: { try? context.viewer(withID: $0) }, place: { [weak self] in self?.place(of: $0) }, frame: { uid in
            (try? context.database()).flatMap { HeaderReader.header(ofSeries: uid, database: $0) }?.frameOfReference
        }, now: { [weak self] in self?.now() ?? Date() })

        try registerCommands(context)
        // As teclas sobre a imagem. O que não é do complemento segue para o IsiX.
        observations.append(try context.interceptInput([.keyDown]) { [weak self] event in self?.handleKey(event) ?? false })
        desk?.captureReconstructionKeys { [weak self] in self?.handleReconstructionKey($0) ?? false }
        observations.append(try context.observe([.imagesAdded, .viewerOpened, .viewerWillClose, .sliceChanged]) { [weak self] event in
            self?.handle(event)
        })
        observations.append(try context.observeMPR { [weak self] event in
            self?.levels?.reconstructionChanged(event)
            self?.planesChanged(event)
        })
        makeRoomForPanel()
        listenEverywhere()
        // Prova de que o IsiX carregou e ativou o complemento; ver PluginLog.
        PluginLog.note("NeuroLaudo \(context.info.version) ativado, \(handlers.count) comandos")
    }

    public func deactivate() {
        QuickWindows.resumeSliding()
        TiltedSlices.restore()
        desk?.watchTransfers(nil)
        desk?.captureGlobalKeys(nil)
        desk?.captureReconstructionKeys(nil)
        _ = desk?.makeRoom(beside: nil)
        observations.forEach { $0.invalidate() }
        observations = []
        handlers = [:]
        autoOpen = nil
        priors = nil
        levels?.stopAll()
        levels = nil
        volumetryTask?.cancel()
        volumetryTask = nil
        levelTask?.cancel()
        levelTask = nil
        presenter?.closeAll()
        presenter = nil
        desk = nil
        reports = ReportStore()
        tracker = StudyTracker()
        memory = ScreenMemory()
        roles = nil
        returning = [:]
        keeper = nil
        closingViewers = []
        context = nil
    }

    // MARK: comandos

    /// Registra um comando no menu do IsiX, com ⌃⌥ + letra se ele tiver uma na paleta.
    private func add(_ id: String, _ title: String, _ placement: IsiXCommand.Placement, needsViewer: Bool = true,
                     to context: IsiXPluginContext, run: @escaping Handler) throws {
        handlers[id] = (title, needsViewer, run)
        let letter = id == Command.panel ? Palette.prefix : Palette.action(id: id)?.key
        let shortcut = letter?.first.map { IsiXKeyboardShortcut($0, modifiers: [.control, .option]) }
        try context.register(IsiXCommand(id: id, title: title, placement: placement, requirement: needsViewer ? .viewer : .none,
                                         shortcut: shortcut)) { [weak self] invocation in
            // O atalho segurado se repete.
            guard let self, !self.isRepeatedKey() else { return }
            self.perform(id, viewer: invocation.viewer, window: invocation.parentWindow, pressed: self.pressedAt())
        }
    }

    /// Comandos que mudam a tela e podem demorar: K, U, Y, X, P e Z.
    private static let screenCommands: Set<String> = [Command.protocolAuto, Command.comparePrior, Command.planes, Command.finish, Command.next, Command.reopen]
    /// Entre ver o que o comando fez e apertar de novo passa mais do que isto.
    static let unseenSeconds: TimeInterval = 0.4

    /// Quando foi apertada a tecla que se trata agora.
    private func pressedAt() -> Date { now().addingTimeInterval(-keyAge()) }

    /// Executa um comando, venha ele do menu, de uma tecla ou do painel. Um erro vira aviso na tela, sem alerta do IsiX.
    /// `pressed`: quando a tecla foi apertada, se não foi agora.
    func perform(_ id: String, viewer given: IsiXViewer?, window: NSWindow?, pressed: Date? = nil) {
        guard let entry = handlers[id], let context else { return }
        // Enquanto as séries abriam, o usuário apertou de novo: ele ainda não tinha visto o que o primeiro toque fez.
        if autoOpenTiming.window > 0, Self.screenCommands.contains(id), let last = lastRun, last.id == id,
           (pressed ?? now()).timeIntervalSince(last.end) < Self.unseenSeconds {
            return PluginLog.note("comando \(id): segundo toque antes de o primeiro terminar, sem efeito")
        }
        defer { lastRun = (id, now()) }
        PluginLog.note("comando \(id)")
        router.disarm()
        if id != Command.levels { levels?.finish(isQuiet: true) }
        if id == Command.finish, finishedAt.map({ now().timeIntervalSince($0) <= 5 }) ?? false, (try? context.frontmostViewer()) == nil { return }
        noticeStudy = nil
        presenter?.showKeys(for: nil, in: window)
        let front = reconstructedViewer ?? given ?? (try? context.frontmostViewer())
        let viewer = Palette.aboutExam.contains(id) ? examViewer(front) : front
        noteFront(front, isCertain: true)
        if let study = ReportCommands.study(of: viewer) { autoOpen?.startedReading(study) }
        do {
            if entry.needsViewer, viewer == nil { throw PluginFailure("Abra uma série do exame e repita o comando.") }
            try entry.run(self, viewer, window)
        } catch {
            PluginLog.note("\(id): não deu. \(Self.describe(error))")
            presenter?.show(.problem(entry.title, Self.describe(error)), in: window)
        }
        refreshPanel()
    }

    /// Com um MPR na frente, é do exame dele que se fala, e não do da série que está atrás.
    private var reconstructedViewer: IsiXViewer? {
        guard let source = desk?.sourceInFront else { return nil }
        return ((try? context?.openViewers()) ?? []).first { place(of: $0) == source }
    }

    private func registerCommands(_ context: IsiXPluginContext) throws {
        // Janelas.
        for preset in NeuroWindowPresets.ct {
            try add(preset.id, preset.title, .imageFilters, to: context) { _, viewer, _ in
                guard let viewer else { return }
                try WindowCommands.apply(preset, to: viewer)
            }
        }
        try add(Command.volumetry, "Volumetria cerebral (pesquisa)…", .imageFilters, to: context) { plugin, viewer, _ in
            guard let viewer else { return }
            try plugin.startVolumetry(in: viewer, context: context)
        }
        try add(Command.lesions, "Lesões no FLAIR (pesquisa)…", .imageFilters, to: context) { plugin, viewer, _ in
            guard let viewer else { return }
            try plugin.startVolumetry(in: viewer, context: context, analysis: .lesions)
        }

        // Medidas e texto para o laudo.
        try add(Command.measure, "Medir (reconhece a medida desenhada)", .roiTools, to: context) { try $0.measure($1, $2) }
        try add(Command.evans, "Índice de Evans", .roiTools, to: context) { plugin, viewer, window in
            try plugin.measured(viewer, window) { front, viewers, _ in try MeasureCommand.evans(plugin.measureScene(front, viewers)) }
        }
        try add(Command.callosal, "Corpo caloso (índice ou ângulo)", .roiTools, to: context) { plugin, viewer, window in
            try plugin.measured(viewer, window) { front, viewers, _ in try MeasureCommand.corpusCallosum(plugin.measureScene(front, viewers)) }
        }
        try add(Command.midline, "Desvio da linha média", .roiTools, to: context) { plugin, viewer, window in
            try plugin.measured(viewer, window) { front, viewers, _ in try MeasureCommand.midline(plugin.measureScene(front, viewers)) }
        }
        try add(Command.hematoma, "Volume de hematoma (A x B x C x 0,52)", .roiTools, to: context) { try $0.hematoma($1, $2) }
        try add(Command.stenosis, "Estenose carotídea (NASCET)", .roiTools, to: context) { try $0.stenosis($1, $2) }
        try add(Command.aspects, "ASPECTS…", .roiTools, needsViewer: false, to: context) { plugin, viewer, _ in plugin.openAspects(viewer) }
        try add(Command.scales, "Escalas visuais (Fazekas, GCA, MTA, Koedam)…", .roiTools, to: context) { try $0.openScales($1, $2) }
        try add(Command.levels, "Níveis da coluna (um clique em cada disco)", .roiTools, to: context) { plugin, viewer, _ in try plugin.markLevels(viewer) }
        try add(Command.reportText, "Texto para o laudo (medidas deste exame)", .roiTools, needsViewer: false, to: context) {
            $0.copyFindings($1, $2)
        }
        try add(Command.technique, "Técnica e exame anterior", .roiTools, needsViewer: false, to: context) { try $0.copyTechnique($1, $2) }
        try add(Command.clinicToggle, ReportCommands.clinicToggleTitle, .roiTools, needsViewer: false, to: context) { plugin, _, window in
            guard let store = plugin.settingsInUse else { return }
            plugin.presenter?.show(ReportCommands.toggleClinic(in: store), in: window)
        }

        // Exames.
        try add(Command.protocolAuto, "Protocolo de neuro (RM ou TC)", .database, needsViewer: false, to: context) { try $0.nextSeries($1, $2) }
        try add(Command.comparePrior, "Comparar com exame anterior", .database, needsViewer: false, to: context) { try $0.compare($1, $2) }
        try add(Command.planes, "MPR no ponto apontado", .database, to: context) { try $0.showPlanes($1, $2) }
        try add(Command.finish, "Concluir o exame", .database, to: context) { try $0.finish($1, $2) }
        try add(Command.closeOthers, "Fechar janelas de outros pacientes", .database, to: context) { try $0.closeOthers($1, $2) }
        try add(Command.next, "Próximo exame da lista", .database, needsViewer: false, to: context) { plugin, viewer, _ in
            try plugin.openNext(viewer)
        }
        try add(Command.reopen, "Voltar ao exame que estava aberto", .database, needsViewer: false, to: context) { plugin, _, window in
            try plugin.reopen(window)
        }
        try add(Command.saveArrangement, "Guardar a arrumação das janelas para este tipo de exame", .database, to: context) {
            try $0.saveArrangement($1, $2)
        }
        try add(Command.autoOpenToggle, "Arrumar o exame sozinho: ligar ou desligar", .database, needsViewer: false, to: context) {
            $0.toggleOption(Command.autoOpenToggle, window: $2)
        }
        try add(Command.digitsToggle, "Números 1 a 6 como janelas de TC: ligar ou desligar", .database, needsViewer: false, to: context) {
            $0.toggleOption(Command.digitsToggle, window: $2)
        }
        try add(Command.seriesNames, "Nomes das séries (para ensinar o NeuroLaudo)", .database, needsViewer: false, to: context) { plugin, _, window in
            plugin.presenter?.show(try SeriesNames.outcome(database: try context.database()), in: window)
        }

        // O botão da barra de ferramentas (Config/Info.plist, IsiXPlanarToolbarCommand) chama o painel, que precisa de uma janela.
        try add(Command.panel, "NeuroLaudo", .other, to: context) { plugin, _, _ in plugin.togglePanel() }
        try add(Command.about, "NeuroLaudo: ajuda", .other, needsViewer: false, to: context) { plugin, _, window in
            plugin.presenter?.show(MeasureOutcome(title: "NeuroLaudo \(context.info.version)", text: HelpText.text, style: .window), in: window)
        }
        // Só no teste automático (IsiX aberto com -NeuroLaudoAutoteste YES).
        if settingsInUse?.bool(forKey: SelfTest.settingsKey) == true { try registerSelfTest(context) }
    }

    private func registerSelfTest(_ context: IsiXPluginContext) throws {
        try add(Command.selfTest, "NeuroLaudo: autoteste", .other, to: context) { _, viewer, _ in
            if let viewer { SelfTest.runAndLog(in: viewer) }
        }
        // Leva a série ao corte do meio, para as capturas do teste automático mostrarem imagem.
        try add(Command.selfTestMiddle, "NeuroLaudo: corte do meio", .other, to: context) { _, viewer, _ in
            guard let viewer else { return }
            let count = try viewer.series().sliceCount
            try viewer.setCurrentSlice(count / 2)
            PluginLog.note("autoteste: corte \(count / 2 + 1) de \(count)")
        }
        try add(Command.selfTestHematoma, "NeuroLaudo: autoteste do hematoma", .other, to: context) { _, viewer, _ in
            if let viewer { SelfTest.runHematomaAndLog(front: viewer, context: context) }
        }
    }

    // MARK: teclas

    /// Tecla segurada: o macOS a repete a cada 30 a 90 ms. Dois toques de verdade levam mais que isto.
    static let heldKeySeconds: TimeInterval = 0.1

    private func handleKey(_ event: IsiXViewerInput) -> Bool {
        // O IsiX pode entregar a mesma tecla duas vezes (se uma janela fecha durante ela), e uma tecla segurada se repete:
        // nos dois casos, vale a primeira.
        if isRepeatedKey(), let last = lastKey, last.code == event.keyCode { return last.isTaken }
        if let last = lastKey, last.code == event.keyCode, event.timestamp > 0, event.timestamp - last.time < Self.heldKeySeconds {
            if last.isTaken { lastKey?.time = event.timestamp }
            if last.isTaken || last.time == event.timestamp { return last.isTaken }
        }
        lastKey = (event.timestamp, event.keyCode, false)
        let isTaken = routeKey(event)
        lastKey?.isTaken = isTaken
        return isTaken
    }

    /// Depois que o IsiX termina de tratar a tecla: o comando pode fechar a própria janela que a recebeu.
    private func afterKey(_ action: @escaping @MainActor @Sendable () -> Void) {
        guard autoOpenTiming.window > 0 else { return action() }
        Task { @MainActor in action() }
    }

    /// O kit só entrega as teclas apertadas sobre as séries; as do MPR chegam por aqui, e as letras são as mesmas. Os números, não: no MPR, são as
    /// janelas do IsiX.
    private func handleReconstructionKey(_ press: KeyPress) -> Bool {
        // Segurada, a tecla que trouxe o MPR (ou que levou de volta às séries) se repete na outra janela.
        if isRepeatedKey(), let last = lastKey, last.code == press.keyCode { return last.isTaken }
        let isNumber = press.keyCode.map { KeyRouter.digits[$0] != nil } ?? false
        let isTaken = !router.isArmed(at: now()) && levels?.handleKey(press) == true
            || !isNumber && (reconstructedViewer ?? (try? context?.frontmostViewer())).map { route(press, in: $0, isCT: false, nil) } ?? false
        lastKey = (0, press.keyCode, isTaken)
        return isTaken
    }

    private func routeKey(_ event: IsiXViewerInput) -> Bool {
        guard let context, let viewer = try? context.viewer(withID: event.viewerID) else { return false }
        let flags = event.modifierFlags
        let press = KeyPress(characters: event.characters, keyCode: event.keyCode, control: flags.contains(.control),
                             option: flags.contains(.option), command: flags.contains(.command), shift: flags.contains(.shift))
        // Depois de N, a letra é de um comando.
        if !router.isArmed(at: now()), levels?.handleKey(press, in: viewer) == true { return true }
        return route(press, in: viewer, isCT: (try? viewer.series().modality)?.uppercased() == "CT", desk?.window(number: event.windowNumber))
    }

    private func route(_ press: KeyPress, in viewer: IsiXViewer, isCT: Bool, _ window: NSWindow?) -> Bool {
        router.takenByIsiX = desk?.keysTakenByIsiX() ?? []
        switch router.route(press, isCT: isCT, now: now()) {
        case .pass:
            return false
        case .arm:
            presenter?.showKeys(for: KeyRouter.armedSeconds, in: window)
        case .disarm:
            presenter?.showKeys(for: nil, in: window)
        case .panel:
            presenter?.showKeys(for: nil, in: window)
            togglePanel()
        case .run(let id):
            presenter?.showKeys(for: nil, in: window)
            let pressed = pressedAt()
            afterKey { [weak self] in self?.perform(id, viewer: viewer.isOpen ? viewer : nil, window: window, pressed: pressed) }
        case .window(let digit):
            presenter?.showKeys(for: nil, in: window)
            guard let preset = NeuroWindowPresets.preset(forDigit: digit) else { return false }
            return (try? WindowCommands.apply(preset, to: viewer)) != nil
        }
        return true
    }

    // MARK: volumetria

    /// Começa a volumetria da série aberta e devolve a tarefa em segundo plano.
    @discardableResult
    func startVolumetry(in viewer: IsiXViewer, context: IsiXPluginContext,
                        analysis: EngineAnalysis = .volumetry) throws -> IsiXTask {
        // Uma análise por vez: as duas usam a mesma memória do Mac (cerca de 6 GB cada).
        if let running = volumetryTask, !running.isFinished {
            throw PluginFailure("Já há uma volumetria ou uma medida de lesões em andamento. Aguarde o resultado.")
        }
        let engine: any VolumetryEngine = self.engine ?? ProcessEngine.standard()
        try engine.checkInstalled()
        let job = try Volumetry.prepare(viewer: viewer, context: context, analysis: analysis)
        PluginLog.note("\(analysis.taskName): série copiada, \(job.geometries.count) cortes, orientação \(job.orientation)")
        // O que fazer na janela quando o motor terminar. Fica na linha principal, como os outros comandos.
        let study = job.studyInstanceUID
        let finish: @MainActor @Sendable (MeasureOutcome, VolumetryStored?) -> Void = { [weak self] outcome, stored in
            self?.finishVolumetry(outcome, stored: stored, study: study, analysis: analysis, context: context)
        }
        let task = try context.startTask(named: analysis.taskName) { progress in
            let done = await Volumetry.perform(job, engine: engine, context: context, progress: progress)
            await finish(done.outcome, done.stored)
        }
        volumetryTask = task
        presenter?.show(MeasureOutcome(title: analysis.taskName, text: "Começou. Leva alguns minutos; pode continuar laudando. "
            + "Um aviso aparece quando terminar.", copyText: ""), in: nil)
        return task
    }

    private func finishVolumetry(_ outcome: MeasureOutcome, stored: VolumetryStored?, study: String,
                                 analysis: EngineAnalysis, context: IsiXPluginContext) {
        let tag = analysis == .volumetry ? "volumetria" : "lesões"
        if let stored {
            if !stored.sentence.isEmpty { record(ReportEntry(kind: analysis.reportKind, sentence: stored.sentence,
                                                             styled: stored.clinicSentences), study: study) }
            let compared = stored.comparedWith.map { ", comparado com o exame de \($0)" } ?? ""
            PluginLog.note("\(tag): concluída, relatório \(stored.reportSeriesUID ?? "-") (\(stored.pages) página(s)\(compared)), "
                + "mapa \(stored.mapSeriesUID ?? "-")")
            // Abre o mapa colorido ao lado do T1. O IsiX já o posiciona no mesmo corte em que o T1 está. Com outro exame na
            // frente, não: o mapa entraria por cima dele.
            if isInFront(study), let map = stored.mapSeriesUID {
                desk?.releaseKeys()
                _ = try? SeriesParts.open(map, database: try context.database())
            }
        } else {
            PluginLog.note("\(tag): não concluída. \(outcome.text.prefix(300))")
        }
        // Chega minutos depois, com o usuário em outro exame: uma janela que espera e diz de quem é o resultado, sem trocar o
        // que ele copiou nem pegar as teclas. O nome do paciente fica só na tela.
        var shown = outcome
        shown.style = .window
        shown.takesKeys = false
        shown.copyText = stored.map { $0.clinicSentences[clinic] ?? $0.sentence } ?? outcome.text
        shown.text = [owner(of: study), whereabouts(of: study)].filter { !$0.isEmpty }.joined(separator: "\n") + "\n\n" + outcome.text
        presenter?.show(shown, in: nil)
        refreshPanel()
    }

    // MARK: apoio

    static func describe(_ error: Error) -> String {
        (error as? LocalizedError)?.errorDescription ?? String(describing: error)
    }
}
