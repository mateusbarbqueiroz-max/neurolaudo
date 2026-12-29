//  NeuroLaudo — arruma sozinho o exame que se abre e abre o que chega.
//
//  • Exame aberto pelo usuário (duplo clique na lista, botão do PACS): o IsiX mostra só a primeira série. Se um
//    protocolo reconhece o exame, o complemento abre as outras séries dele.
//  • Exame ainda chegando do PACS: o complemento espera ele parar de chegar. Se isso demora, só avisa, para não
//    mexer nas janelas de quem já começou a ler.
//  • Exame que chega sem ninguém pedir: abre só se não há nada na tela.
//
//  Cada lote de imagens recebidas é um aviso «completo» do IsiX, então o fim da chegada é o silêncio: alguns
//  segundos sem imagem nova do exame.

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

@MainActor final class AutoOpen {
    static let settingsKey = "NeuroLaudoAbrirAoChegar"

    /// Esperas, em segundos. Os testes usam zero, que faz tudo na hora.
    struct Timing: Sendable {
        /// Sem imagem nova por este tempo, o exame parou de chegar. O IsiX confere a pasta de chegada a cada poucos segundos.
        var quiet: TimeInterval = 10
        /// Entre a primeira janela e a arrumação: o IsiX pode estar abrindo as outras séries por conta própria.
        var window: TimeInterval = 0.6
        /// Depois disto, o exame que acaba de chegar não é mais rearrumado, só avisado.
        var late: TimeInterval = 20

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
    /// Pergunta, antes de arrumar um exame, se ele já foi posto na tela de outro jeito (ao lado do que se lia).
    var takeOver: ((_ study: String) -> Bool)?
    /// Um exame que não está na tela terminou de chegar.
    var didArrive: ((_ study: String) -> Void)?
    /// Um exame da tela terminou de chegar. Verdadeiro se ele está em uma comparação, que se completa sozinha.
    var didComplete: ((_ study: String) -> Bool)?

    /// Exames chegando e a hora da última imagem de cada um.
    private var lastImage: [String: Date] = [:]
    /// Exames abertos enquanto ainda chegavam, e quando.
    private var openedWhileArriving: [String: Date] = [:]
    /// Exames com janela aberta sobre os quais já se decidiu.
    private var settled: Set<String> = []
    private var quietDepth = 0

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

    /// Abre janelas a pedido de um comando do complemento, sem que elas contem como «o usuário abriu um exame» e sem que o
    /// IsiX as arrume a cada uma: quem chama arruma no fim.
    func quietly<T>(_ body: () throws -> T) rethrows -> T {
        quietDepth += 1
        defer { quietDepth -= 1 }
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

    func imagesAdded(_ added: IsiXImagesAdded) {
        let moment = now()
        for study in Self.arrivingStudies(added) { lastImage[study] = moment }
        guard added.isComplete else { return }
        after(timing.quiet) { [weak self] in self?.checkArrivals() }
    }

    private func checkArrivals() {
        let limit = now().addingTimeInterval(0.05 - timing.quiet)
        let ended = lastImage.filter { $0.value <= limit }.map(\.key)
        // Vários exames chegando juntos: nenhum abre sozinho.
        let isAlone = lastImage.count == 1
        for study in ended {
            lastImage[study] = nil
            arrived(study, isAlone: isAlone)
        }
    }

    /// Ainda está chegando: a última imagem veio há pouco.
    func isArriving(_ study: String) -> Bool { lastImage[study] != nil }

    private func arrived(_ study: String, isAlone: Bool) {
        let opened = openedWhileArriving.removeValue(forKey: study)
        let viewers = (try? context.openViewers()) ?? [], isShown = viewers.contains { ReportCommands.study(of: $0) == study }
        if isShown, didComplete?(study) == true { return }
        if !isShown, !viewers.isEmpty { didArrive?(study) }
        guard isEnabled else { return }
        if isShown {
            guard let opened else { return }
            if now().timeIntervalSince(opened) <= timing.late { arrange(study) } else { didArrange?(study, nil) }
        } else if isAlone, viewers.isEmpty {
            open(study)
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
        guard lastImage[study] != nil else { return after(timing.window) { [weak self] in self?.arrange(study) } }
        openedWhileArriving[study] = now()
        // Ao lado do exame que se lia, ele já pode ficar, mesmo incompleto.
        after(timing.window) { [weak self] in _ = self?.takeOver?(study) }
    }

    /// Este exame não deve ser arrumado sozinho enquanto estiver na tela.
    func leaveAlone(_ study: String) { settled.insert(study) }

    /// A última janela do exame fechou: aberto de novo, é arrumado de novo.
    func studyClosed(_ study: String) {
        settled.remove(study)
        openedWhileArriving[study] = nil
    }

    private func arrange(_ study: String) {
        guard isEnabled, takeOver?(study) != true else { return }
        // Com mais de uma janela, o IsiX (ou o usuário) já escolheu como abrir.
        let viewers = ((try? context.openViewers()) ?? []).filter { ReportCommands.study(of: $0) == study }
        guard viewers.count == 1 else { return }
        do {
            let exam = try quietly { try ProtocolCommands.apply(context: context, studyUID: study, onlyRecognized: true, store: store, swap: swap) }
            didArrange?(study, exam)
        } catch {
            PluginLog.note("exame aberto não foi arrumado: \(NeuroLaudoPlugin.describe(error))")
        }
    }
}
