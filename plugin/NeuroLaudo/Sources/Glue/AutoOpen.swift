//  NeuroLaudo — arruma sozinho o exame que se abre e abre o que chega.
//
//  • Exame aberto pelo usuário (duplo clique na lista, botão do PACS): o IsiX mostra só a primeira série. Se um
//    protocolo reconhece o exame, o complemento abre as outras séries dele.
//  • Exame ainda chegando do PACS: o complemento espera ele acabar de chegar. A quem já começou a ler (rolou uma série,
//    usou um comando), só avisa, sem mexer nas janelas.
//  • Exame que chega sem ninguém pedir: abre só se não há nada na tela, e fica na lista se o IsiX está buscando exames
//    sozinho (Rede › Janela de consulta/recuperação automática): entre um laudo e o seguinte, a tela vazia é de quem lê.
//
//  O IsiX diz quantas imagens o PACS prometeu e se ainda está recebendo: com a transferência acabada e todas no banco de
//  dados, o exame está completo. Sem essa informação (exame enviado por outro computador, por exemplo), o fim é o
//  silêncio, alguns segundos sem imagem nova: cada lote recebido é um aviso «completo» do IsiX.

import Foundation
import IsiXPluginKit

/// Onde o complemento guarda suas opções. Em macOS, as preferências do IsiX.
@MainActor protocol SettingsStore: AnyObject {
    func bool(forKey key: String) -> Bool?
    func set(_ value: Bool, forKey key: String)
    func text(forKey key: String) -> String?
    func set(_ value: String, forKey key: String)
}

@MainActor final class DefaultsStore: SettingsStore {
    func bool(forKey key: String) -> Bool? {
        UserDefaults.standard.object(forKey: key) == nil ? nil : UserDefaults.standard.bool(forKey: key)
    }

    func set(_ value: Bool, forKey key: String) {
        UserDefaults.standard.set(value, forKey: key)
    }

    func text(forKey key: String) -> String? { UserDefaults.standard.string(forKey: key) }

    func set(_ value: String, forKey key: String) {
        UserDefaults.standard.set(value, forKey: key)
    }
}

@MainActor final class MemoryStore: SettingsStore {
    private var values: [String: Bool] = [:]
    private var texts: [String: String] = [:]
    func bool(forKey key: String) -> Bool? { values[key] }
    func set(_ value: Bool, forKey key: String) { values[key] = value }
    func text(forKey key: String) -> String? { texts[key] }
    func set(_ value: String, forKey key: String) { texts[key] = value }
}

/// As buscas automáticas do IsiX (Rede › Janela de consulta/recuperação automática), como ele as guarda nas preferências.
enum AutomaticFetch {
    static let settingsKey = "savedAutoDICOMQuerySettingsArray"

    /// Alguma busca com intervalo marcado recupera o que encontra?
    static func brings(_ saved: [Any]?) -> Bool {
        (saved ?? []).contains { item in
            guard let query = item as? [String: Any] else { return false }
            return number(query["autoRetrieving"]) != 0 && number(query["autoRefreshQueryResults"]) != 0
        }
    }

    /// O IsiX aceita o número guardado como texto.
    private static func number(_ value: Any?) -> Int { (value as? NSNumber)?.intValue ?? Int(value as? String ?? "") ?? 0 }
}

@MainActor final class AutoOpen {
    static let settingsKey = "NeuroLaudoAbrirAoChegar"
    /// Uma transferência sem imagem nova por este tempo não vai acabar, diga o IsiX o que disser.
    static let abandonedSeconds: TimeInterval = 120

    /// Esperas, em segundos. Os testes usam zero, que faz tudo na hora.
    struct Timing: Sendable {
        /// Sem imagem nova por este tempo, o exame parou de chegar. O IsiX confere a pasta de chegada a cada poucos segundos.
        var quiet: TimeInterval = 10
        /// Entre a primeira janela e a arrumação: o IsiX pode estar abrindo as outras séries por conta própria.
        var window: TimeInterval = 0.6

        static let immediate = Timing(quiet: 0, window: 0)
    }

    private let store: SettingsStore
    private let context: IsiXPluginContext
    private let timing: Timing
    var now: () -> Date = { Date() }
    /// As séries do protocolo foram abertas (`exam`) ou, se `nil`, o exame terminou de chegar tarde demais para arrumar.
    var didArrange: ((_ study: String, _ exam: ArrangedExam?) -> Void)?
    /// Troca a série de uma janela; o localizador dá lugar à primeira série do protocolo.
    var swap: ((SeriesPlace, String) -> Bool)?
    /// Passa a janela de uma série já vista a outra do exame ou, com `nil`, fecha a janela. Devolve se conseguiu.
    var turn: ((SeriesPlace, String?) -> Bool)?
    /// Pergunta, antes de arrumar um exame, se ele já foi posto na tela de outro jeito (ao lado do que se lia).
    var takeOver: ((_ study: String) -> Bool)?
    /// Um exame que não está na tela terminou de chegar.
    var didArrive: ((_ study: String) -> Void)?
    /// Um exame da tela terminou de chegar. Verdadeiro se ele está em uma comparação, que se completa sozinha.
    var didComplete: ((_ study: String) -> Bool)?
    /// Chegaram mais séries de um exame da tela, já arrumado.
    var didGrow: ((_ study: String, _ series: Set<String>) -> Void)?
    /// O exame ficou como o IsiX o abriu: não havia o que arrumar.
    var didLeaveAsOpened: ((_ study: String) -> Void)?
    /// Chegaram mais imagens de um exame que não está na tela. Verdadeiro se ele já foi concluído: não volta sozinho.
    var didArriveLate: ((_ study: String) -> Bool)?
    /// Na frente está o exame de outro paciente: o usuário já passou a ele.
    var isBehind: ((_ study: String) -> Bool)?

    /// O que o IsiX sabe da transferência de um exame.
    var transfer: ((_ study: String) -> Transfer?)?
    /// O IsiX está buscando exames sozinho: o que chega não foi pedido agora.
    var fetchesAlone: (() -> Bool)?
    /// Em quantos monitores o IsiX põe imagens.
    var imageScreens: (() -> Int)?
    /// As séries que estavam na tela quando este exame saiu dela, se ele voltou: a miniatura de uma ficou marcada na lista do IsiX, que abre
    /// o exame por ela sem ninguém a escolher.
    var leftSelected: ((_ study: String) -> Set<String>)?
    /// Antes de abrir séries: para o IsiX, as teclas do atalho deixam de estar apertadas.
    var releaseKeys: (() -> Void)?
    /// Um aviso do IsiX está na tela, à espera de resposta.
    var isAskingUser: (() -> Bool)?
    /// Por causa dele, um exame vai esperar (`true`), ou a resposta veio (`false`).
    var isHeldByAlert: ((Bool) -> Void)?

    /// Exames chegando e a hora da última imagem de cada um.
    private var lastImage: [String: Date] = [:]
    /// Quantas imagens o PACS prometeu de cada exame que está vindo.
    private var promised: [String: Int] = [:]
    /// Exames que o usuário fechou enquanto chegavam: não voltam sozinhos para a tela.
    private var dismissed: Set<String> = []
    /// Exames em que o usuário já mexeu enquanto chegavam; o corte e o número de cortes de cada janela da última vez.
    private var started: Set<String> = []
    private var lastSlices: [IsiXViewerID: (slice: Int, count: Int)] = [:]
    /// Exames abertos enquanto ainda chegavam.
    private var openedWhileArriving: Set<String> = []
    /// Exames com janela aberta sobre os quais já se decidiu.
    private var settled: Set<String> = []
    /// Exames prontos para arrumar que esperam o de outro paciente sair da frente, e se já eram lidos.
    private var behind: [String: Bool] = [:]
    /// As séries que chegaram de cada exame desde a última vez em que ele terminou de chegar.
    private var newSeries: [String: Set<String>] = [:]
    private var quietDepth = 0
    /// O que espera a resposta a um aviso do IsiX, na ordem em que aconteceu, e se na última olhada não havia aviso.
    private var waiting: [@MainActor @Sendable () -> Void] = []
    private var wasFree = false

    init(store: SettingsStore, context: IsiXPluginContext, timing: Timing) {
        self.store = store
        self.context = context
        self.timing = timing
    }

    /// Ligado até o usuário desligar.
    var isEnabled: Bool {
        get { store.bool(forKey: Self.settingsKey) ?? true }
        set { store.set(newValue, forKey: Self.settingsKey) }
    }

    private func after(_ seconds: TimeInterval, _ work: @escaping @MainActor @Sendable () -> Void) {
        guard seconds > 0 else { return work() }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            work()
        }
    }

    // MARK: um aviso do IsiX à espera de resposta

    /// Faz agora ou, com um aviso do IsiX na tela, depois da resposta. Com o aviso (a limpeza do disco diz quantos exames apagou), ele
    /// não arruma janelas: as séries ficariam em cascata no canto, também depois do OK. Com os links, o IsiX também espera.
    private func whenAnswered(_ work: @escaping @MainActor @Sendable () -> Void) {
        guard !waiting.isEmpty || isAskingUser?() == true else { return work() }
        waiting.append(work)
        guard waiting.count == 1 else { return }
        PluginLog.note("aviso do IsiX na tela: o exame espera a resposta")
        isHeldByAlert?(true)
        wasFree = false
        lookAgain()
    }

    /// Um exame espera a resposta a um aviso do IsiX.
    var isWaitingForAnswer: Bool { !waiting.isEmpty }

    private func lookAgain() {
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 300_000_000)
            guard let self else { return }
            self.lookForAnswer()
            if !self.waiting.isEmpty { self.lookAgain() }
        }
    }

    /// Duas olhadas seguidas sem aviso: o IsiX emenda um no outro, e o que ele mesmo deixou para depois da resposta vem primeiro.
    func lookForAnswer() {
        let isFree = isAskingUser?() != true, wasFree = wasFree
        self.wasFree = isFree
        guard isFree, wasFree else { return }
        let works = waiting
        waiting = []
        if !works.isEmpty { isHeldByAlert?(false) }
        for work in works { work() }
    }

    /// Com as janelas do exame já montadas e nenhum aviso do IsiX à espera de resposta.
    private func soon(_ work: @escaping @MainActor @Sendable () -> Void) {
        after(timing.window) { [weak self] in self?.whenAnswered(work) }
    }

    /// Abre janelas a pedido de um comando do complemento, sem que elas contem como «o usuário abriu um exame» e sem que o
    /// IsiX as arrume a cada uma: quem chama arruma no fim.
    func quietly<T>(_ body: () throws -> T) rethrows -> T {
        quietDepth += 1
        defer { quietDepth -= 1 }
        releaseKeys?()
        return try QuickWindows.without([QuickWindows.tiling], body)
    }

    // MARK: chegada

    /// Os exames das imagens que chegaram. Se o IsiX informou quais vieram pela rede, só essas contam: arquivos
    /// importados à mão no mesmo momento não disparam a abertura.
    static func arrivingStudies(_ added: IsiXImagesAdded) -> Set<String> {
        let fromNetwork = Set(added.sopInstanceUIDsByCallingAETitle.values.joined())
        let images = fromNetwork.isEmpty ? added.images : added.images.filter { fromNetwork.contains($0.sopInstanceUID) }
        return Set(images.map(\.studyInstanceUID))
    }

    /// Os exames que chegam com estas imagens. O que nasce neste Mac não é chegada, e sem isto traria de volta à tela o exame
    /// que acabou de ser concluído: as marcas que o IsiX guarda no exame quando a janela fecha (uma série SR) e as séries
    /// que o NeuroLaudo grava. Em um exame que já está chegando, tudo conta.
    func arriving(_ added: IsiXImagesAdded) -> Set<String> {
        Self.arrivingStudies(added).filter { study in
            if isArriving(study) { return true }
            let images = added.images.filter {
                $0.studyInstanceUID == study && !ProtocolCommands.nonImageModalities.contains(($0.modality ?? "").uppercased())
            }
            return Set(images.map(\.seriesInstanceUID)).contains { uid in
                let series = (try? context.database()).flatMap { try? HeaderReader.info(ofSeries: uid, database: $0) }
                return series?.description.hasPrefix("NeuroLaudo") != true
            }
        }
    }

    /// Entraram imagens nestes exames (`arriving`); `isComplete`: todas as que o IsiX leu desta vez.
    func imagesAdded(_ added: IsiXImagesAdded, to studies: Set<String>, isComplete: Bool) {
        let moment = now()
        for study in studies { lastImage[study] = moment }
        for image in added.images where studies.contains(image.studyInstanceUID) {
            newSeries[image.studyInstanceUID, default: []].insert(image.seriesInstanceUID)
        }
        guard isComplete, !studies.isEmpty else { return }
        for study in studies { transferChanged(study) }
        after(timing.quiet) { [weak self] in self?.checkArrivals() }
    }

    /// A transferência de um exame andou ou acabou. Com ela acabada e todas as imagens no banco de dados, não há o que esperar.
    func transferChanged(_ study: String) {
        if let transfer = transfer?(study), transfer.isRunning {
            promised[study] = max(promised[study] ?? 0, transfer.expected)
            return
        }
        guard lastImage[study] != nil, let expected = promised[study], expected > 0 else { return }
        let count = ((try? context.database().series(inStudy: study)) ?? []).reduce(0) { $0 + $1.imageCount }
        PluginLog.note("transferência acabou: \(count) de \(expected) imagens no banco de dados")
        if count >= expected { ended([study]) } else { after(timing.quiet) { [weak self] in self?.checkArrivals() } }
    }

    func checkArrivals() {
        let moment = now(), silent = lastImage.filter { moment.timeIntervalSince($0.value) >= timing.quiet - 0.05 }
        // Uma pausa da rede não é o fim: o IsiX sabe que o PACS ainda está mandando.
        let paused = silent.filter { transfer?($0.key)?.isRunning == true && moment.timeIntervalSince($0.value) < Self.abandonedSeconds }
        if !paused.isEmpty, timing.quiet > 0 { after(timing.quiet) { [weak self] in self?.checkArrivals() } }
        let complete = silent.keys.filter { paused[$0] == nil }
        if !complete.isEmpty { PluginLog.note("chegada em silêncio: \(complete.count) exame(s), \(paused.count) ainda em transferência") }
        ended(complete)
    }

    private func ended(_ studies: [String]) {
        // Vários exames chegando juntos: nenhum abre sozinho.
        let isAlone = lastImage.count == 1
        whenAnswered { [weak self] in
            for study in studies { self?.endArrival(study, isAlone: isAlone) }
        }
    }

    private func endArrival(_ study: String, isAlone: Bool) {
        // Enquanto um aviso do IsiX esperava resposta, o mesmo exame pode ter parado de chegar mais de uma vez.
        guard lastImage.removeValue(forKey: study) != nil else { return }
        promised[study] = nil
        arrived(study, isAlone: isAlone)
    }

    // MARK: quem já está lendo

    /// O usuário usou um comando neste exame.
    func startedReading(_ study: String) {
        if openedWhileArriving.contains(study), started.insert(study).inserted { PluginLog.note("leitura começou enquanto o exame chegava") }
    }

    /// Uma série mudou de corte. Enquanto as imagens entram, o IsiX recarrega a série: o corte muda de número, ou o aviso se
    /// repete, sem ninguém rolar. Só conta outro corte com o mesmo número de cortes da última vez.
    func scrolled(_ id: IsiXViewerID, to slice: Int) {
        guard !openedWhileArriving.isEmpty || !behind.isEmpty, let viewer = try? context.viewer(withID: id), let count = try? viewer.series().sliceCount,
              let study = ReportCommands.study(of: viewer) else { return }
        guard let last = lastSlices.updateValue((slice, count), forKey: id), last.count == count, last.slice != slice else { return }
        startedReading(study)
        // Esperava a vez atrás de outro paciente, e o usuário veio a ele: as janelas ficam como estão.
        if behind[study] != nil, isBehind?(study) != true {
            behind[study] = nil
            didArrange?(study, nil)
        }
    }

    /// Ainda está chegando: a última imagem veio há pouco, ou o PACS ainda está mandando.
    func isArriving(_ study: String) -> Bool { lastImage[study] != nil || transfer?(study)?.isRunning == true }

    private func arrived(_ study: String, isAlone: Bool) {
        let wasOpened = openedWhileArriving.remove(study) != nil, isBeingRead = started.remove(study) != nil
        let wasClosed = dismissed.remove(study) != nil, series = newSeries.removeValue(forKey: study) ?? []
        if openedWhileArriving.isEmpty, behind.isEmpty { lastSlices = [:] }
        let viewers = (try? context.openViewers()) ?? [], isShown = viewers.contains { ReportCommands.study(of: $0) == study }
        if isShown, didComplete?(study) == true { return }
        if !isShown, !viewers.isEmpty { didArrive?(study) }
        if !isShown, didArriveLate?(study) == true { return }
        guard isEnabled else { return }
        if isShown {
            guard wasOpened else { return didGrow?(study, series) ?? () }
            PluginLog.note("exame completo\(isBeingRead ? ", já em leitura: as janelas ficam como estão" : "")")
            settle(study, isBeingRead: isBeingRead)
        } else if isAlone, !wasClosed, viewers.isEmpty {
            if fetchesAlone?() == true { return PluginLog.note("exame da busca automática do IsiX: fica na lista") }
            open(study)
        }
    }

    /// O exame está inteiro: é arrumado ou, se já era lido, só vale o aviso. Atrás do de outro paciente, espera a vez: as janelas
    /// dele viriam por cima do que se lê.
    private func settle(_ study: String, isBeingRead: Bool) {
        if isBehind?(study) == true {
            behind[study] = isBeingRead
            PluginLog.note("exame pronto atrás do de outro paciente: espera a vez")
        } else if isBeingRead {
            didArrange?(study, nil)
        } else {
            arrange(study)
        }
    }

    /// Um exame saiu da tela: os que esperavam atrás dele têm a vez.
    private func settleThoseBehind() {
        for (study, isBeingRead) in behind where isBehind?(study) != true {
            behind[study] = nil
            settle(study, isBeingRead: isBeingRead)
        }
    }

    /// Abre um exame que chegou: pelo protocolo de neuro ou, se ele não é reconhecido, a primeira série.
    private func open(_ study: String) {
        settled.insert(study)
        do {
            let opened = try quietly { try ProtocolCommands.openArrived(studyUID: study, context: context, store: store) }
            guard !opened.opened.isEmpty else { return }
            PluginLog.note("exame recebido aberto: \(opened.opened.count) série(s)")
            didArrange?(study, opened)
        } catch {
            PluginLog.note("exame recebido não pôde ser aberto: \(NeuroLaudoPlugin.describe(error))")
        }
    }

    // MARK: abertura

    /// Uma janela passou a mostrar um exame de um paciente que não estava na tela.
    func studyOpened(_ study: String) {
        guard isEnabled, quietDepth == 0, !settled.contains(study) else { return }
        settled.insert(study)
        guard isArriving(study) else { return soon { [weak self] in self?.settle(study, isBeingRead: false) } }
        openedWhileArriving.insert(study)
        dismissed.remove(study)
        if lastImage[study] == nil {
            // O IsiX abriu o exame antes de avisar que ele está chegando.
            lastImage[study] = now()
            transferChanged(study)
            if timing.quiet > 0 { after(timing.quiet) { [weak self] in self?.checkArrivals() } }
        }
        // Ao lado do exame que se lia, ele já pode ficar, mesmo incompleto.
        soon { [weak self] in _ = self?.takeOver?(study) }
    }

    /// Este exame foi pedido para comparar: não abre sozinho ao chegar.
    func expectAside(_ study: String) { dismissed.insert(study) }

    /// Este exame não deve ser arrumado sozinho enquanto estiver na tela.
    func leaveAlone(_ study: String) {
        settled.insert(study)
        behind[study] = nil
    }

    /// A última janela do exame fechou: aberto de novo, é arrumado de novo.
    func studyClosed(_ study: String) {
        settled.remove(study)
        openedWhileArriving.remove(study)
        started.remove(study)
        behind[study] = nil
        if isArriving(study) { dismissed.insert(study) }
        if !behind.isEmpty { soon { [weak self] in self?.settleThoseBehind() } }
    }

    /// O outro exame do paciente saiu da tela, concluído: este é arrumado como se fosse aberto agora.
    func studyLeftAlone(_ study: String) {
        studyClosed(study)
        studyOpened(study)
    }

    private func arrange(_ study: String) {
        guard isEnabled, takeOver?(study) != true else { return }
        // Sozinho, o IsiX abre uma série em cada monitor de imagens. Com mais janelas, o protocolo dele (ou o usuário) já escolheu como abrir.
        let viewers = ((try? context.openViewers()) ?? []).filter { ReportCommands.study(of: $0) == study }
        guard !viewers.isEmpty else { return }
        guard viewers.count <= max(1, imageScreens?() ?? 1) else { return didLeaveAsOpened?(study) ?? () }
        do {
            let exam = try quietly {
                try ProtocolCommands.apply(context: context, studyUID: study, onlyRecognized: true, leftSelected: leftSelected?(study) ?? [],
                                           store: store, swap: swap)
            }
            didArrange?(study, exam)
        } catch {
            PluginLog.note("exame aberto não foi arrumado: \(NeuroLaudoPlugin.describe(error))")
            didLeaveAsOpened?(study)
        }
    }
}
