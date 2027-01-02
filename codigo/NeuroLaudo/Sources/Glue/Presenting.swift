//  NeuroLaudo — o que o complemento mostra e o que ele pede às janelas do IsiX. As versões com AppKit ficam em UI/;
//  os testes usam as silenciosas, que só guardam o que foi pedido.

#if canImport(AppKit)
import AppKit
#endif
import Foundation
import IsiXPluginKit

/// Uma linha do painel: uma frase pronta, que um clique copia.
struct PanelLine: Equatable, Sendable {
    var id: String
    var label: String
    var text: String
    var warning: String? = nil
    /// Uma medida, que o usuário pode tirar do texto.
    var isRemovable = false
}

/// O que o painel mostra sobre o exame da frente. O nome do paciente só aparece na tela: não é copiado nem registrado.
struct PanelState: Equatable, Sendable {
    var patient = ""
    var exam = ""
    var clinic = ClinicStyle.standard
    var lines: [PanelLine] = []
    /// Séries do exame que ainda não foram abertas.
    var unopened: [String] = []
    /// Outros pacientes com janela aberta.
    var otherPatients = 0
    var finishedToday = 0
    var options: [PanelOption] = []
}

/// Uma opção que o painel liga e desliga.
struct PanelOption: Equatable, Sendable {
    var id: String
    var title: String
    var isOn: Bool
}

/// O que o usuário pode fazer no painel.
struct PanelActions: Sendable {
    var run: @MainActor @Sendable (_ command: String) -> Void
    var copyLine: @MainActor @Sendable (_ line: String) -> Void
    var removeLine: @MainActor @Sendable (_ line: String) -> Void
    var toggle: @MainActor @Sendable (_ option: String) -> Void
    /// Outra janela veio para a frente, ou o painel abriu.
    var refresh: @MainActor @Sendable () -> Void
    /// O usuário levou o painel para outro lugar.
    var moved: @MainActor @Sendable () -> Void
    /// O usuário fechou o painel pelo botão dele.
    var closed: @MainActor @Sendable () -> Void
}

/// O que o painel do ASPECTS pede ao complemento.
struct AspectsActions: Sendable {
    /// A marcação mudou (`nil`: o painel foi limpo). Devolve o novo aviso: para que exame foi a pontuação, ou por que não foi guardada.
    var changed: @MainActor @Sendable (AspectsChoice?) -> String
    /// A frase no formato da clínica.
    var sentence: @MainActor @Sendable (AspectsChoice) -> String
    /// O usuário terminou: a frase é copiada.
    var done: @MainActor @Sendable (AspectsChoice) -> Void
}

/// Um texto escrito por cima da imagem, sem ser uma marca do IsiX.
struct ImageLabel: Equatable, Sendable {
    enum Place: Equatable, Sendable {
        /// No alto da janela, no meio.
        case top
        /// Ao lado de um disco, do lado em que `at` está; em pixels da imagem.
        case beside(IsiXPixelPoint, at: IsiXPixelPoint)
    }

    enum Style: Equatable, Sendable {
        /// O nível do corte, grande.
        case level
        /// O nome de um disco.
        case disc
        /// O que fazer agora.
        case hint
    }

    var text: String
    var style: Style
    var place: Place
    /// Com um ponto no próprio disco, enquanto se marca.
    var showsDot = false
    /// Onde os eixos do MPR se cruzam: eles são desenhados por cima, e o texto do alto fica ao lado deles.
    var axes: IsiXPixelPoint?
}

/// O que o complemento mostra ao usuário.
@MainActor protocol Presenting: AnyObject {
    /// Escreve sobre a imagem que o IsiX está desenhando. `pointSize`: um ponto da tela, em pixels da imagem, se o IsiX disse.
    func draw(_ labels: [ImageLabel], on canvas: CGContext, pointSize: Double?)
    /// Mostra um resultado do jeito que ele pede (`outcome.style`) e copia o que ele manda copiar.
    func show(_ outcome: MeasureOutcome, in window: NSWindow?)
    /// Tira o aviso que estiver na tela.
    func hideNotice()
    /// Copia um texto sem mostrar nada.
    func copy(_ text: String)
    /// Abre o painel do ASPECTS do exame `study`, com o aviso `note` (para que exame vai a pontuação).
    func showAspects(for study: String?, note: String, actions: AspectsActions)
    /// Abre o painel das escalas visuais com as notas já dadas. `onChange` recebe cada mudança; `onDone`, as notas quando o
    /// usuário termina.
    func askScales(_ scales: VisualScales, in window: NSWindow?, onChange: @escaping @MainActor @Sendable (VisualScales) -> Void,
                   onDone: @escaping @MainActor @Sendable (VisualScales) -> Void)
    /// Fecha os painéis das escalas e do ASPECTS: o exame deles saiu da frente.
    func closeTools()
    /// Mostra as letras dos comandos enquanto a próxima tecla é esperada; `nil` esconde.
    func showKeys(for seconds: TimeInterval?, in window: NSWindow?)
    /// O painel fixo.
    var isPanelVisible: Bool { get }
    /// Onde o painel está, ou onde vai aparecer.
    var panelFrame: CGRect { get }
    func showPanel(_ state: PanelState, actions: PanelActions)
    func updatePanel(_ state: PanelState)
    func hidePanel()
    /// Fecha o que estiver aberto, ao desativar o complemento.
    func closeAll()
}

/// Guarda o que seria mostrado, sem interface: para testes e para compilar sem AppKit.
@MainActor final class SilentPresenter: Presenting {
    /// O que foi escrito sobre as imagens.
    var drawn: [ImageLabel] = []
    func draw(_ labels: [ImageLabel], on canvas: CGContext, pointSize: Double?) { drawn += labels }

    var shown: [MeasureOutcome] = []
    /// O que foi para a área de transferência, na ordem.
    var copied: [String] = []
    var aspectsRequests = 0
    var aspectsStudy: String?
    var aspectsNote: String?
    /// O que o painel do ASPECTS chamaria; os testes o chamam no lugar do usuário.
    var aspectsActions: AspectsActions?
    var aspectsChange: (@MainActor @Sendable (AspectsChoice?) -> String)? { aspectsActions?.changed }
    /// As notas que o usuário daria; `nil`: ele fecha o painel sem terminar.
    var scalesAnswer: VisualScales?
    var scalesShown: VisualScales?
    /// O que o painel das escalas chamaria a cada nota.
    var scalesChanged: (@MainActor @Sendable (VisualScales) -> Void)?
    var keysShown = false
    var panel: PanelState?
    var panelActions: PanelActions?

    func show(_ outcome: MeasureOutcome, in window: NSWindow?) {
        shown.append(outcome)
        if outcome.style == .notice, let text = outcome.copied { copied.append(text) }
    }

    /// Quantas vezes um aviso foi tirado antes da hora.
    var hidden = 0
    func hideNotice() { hidden += 1 }

    func copy(_ text: String) { copied.append(text) }

    func showAspects(for study: String?, note: String, actions: AspectsActions) {
        aspectsRequests += 1
        aspectsStudy = study
        aspectsNote = note
        aspectsActions = actions
    }

    func askScales(_ scales: VisualScales, in window: NSWindow?, onChange: @escaping @MainActor @Sendable (VisualScales) -> Void,
                   onDone: @escaping @MainActor @Sendable (VisualScales) -> Void) {
        scalesShown = scales
        scalesChanged = onChange
        if let scalesAnswer { onDone(scalesAnswer) }
    }

    /// Quantas vezes os painéis das escalas e do ASPECTS foram fechados pelo complemento.
    var toolsClosed = 0
    func closeTools() { toolsClosed += 1 }

    func showKeys(for seconds: TimeInterval?, in window: NSWindow?) { keysShown = seconds != nil }

    var isPanelVisible: Bool { panel != nil }
    var panelFrame = CGRect.zero
    func showPanel(_ state: PanelState, actions: PanelActions) { panel = state; panelActions = actions }
    func updatePanel(_ state: PanelState) { if panel != nil { panel = state } }
    func hidePanel() { panel = nil }
    func closeAll() { panel = nil }
}

/// Uma série do banco, para achar a janela dela.
struct SeriesPlace: Hashable, Sendable {
    var study: String
    var series: String
}

/// O exame atual e o anterior lado a lado.
struct ShownPair {
    /// As janelas do exame atual e do anterior.
    var viewer: IsiXViewerID
    var priorViewer: IsiXViewerID
    var current: SeriesPlace
    var prior: SeriesPlace
    /// O exame que só entrou na tela para comparar: ao desfazer o par, ele fecha.
    var closes: String?
    /// À direita ainda não está a série equivalente: o exame anterior está chegando do PACS.
    var isWaiting = false
    /// As séries que existem nos dois exames; vazio até a primeira troca pelo teclado.
    var plans: [CompareCommand.Plan] = []
    /// Os pares de cortes, nas séries feitas em blocos, um por disco: a trava do IsiX os segue. `nil` nas outras.
    var twins: BlockTwins?
}

/// O que o complemento pede às janelas do IsiX e o kit não oferece. Usa os comandos de menu do próprio IsiX.
/// A transferência de um exame do PACS para este computador.
struct Transfer: Equatable, Sendable {
    var isRunning: Bool
    /// Quantas imagens o PACS disse que manda; zero se ele não disse.
    var expected: Int
}

/// O ponto de uma imagem em que o ponteiro está.
struct PointedImage {
    var place: SeriesPlace
    /// Com a janela dividida em vários cortes, não é sempre o da vez. `nil`: o da vez.
    var slice: Int?
    /// Em pixels; o centro do primeiro é 0,0.
    var pixel: IsiXPixelPoint
}

/// O que o kit não diz de um MPR que está na tela.
struct PlanesOnScreen: Equatable, Sendable {
    /// Largura e altura da janela, em pontos.
    var window: [Double]
    /// A largura de cada um dos três quadros, em pontos; zero se está escondido.
    var widths: [Double]
    var slab: PlaneSlab?
}

@MainActor protocol DeskManaging: AnyObject {
    /// Janela › Janelas do visualizador 2D lado a lado. A janela de `focus` fica ativa; sem ela, a que já estava na frente.
    /// As séries de `order` ocupam os lugares nessa ordem, da esquerda para a direita e de cima para baixo, e as outras vêm
    /// depois; com `order` vazio, cada janela fica no lugar em que está.
    func tile(focus: SeriesPlace?, order: [SeriesPlace])
    /// As séries à mostra, na ordem de leitura das janelas.
    var placesInReadingOrder: [SeriesPlace] { get }
    /// Em quantos monitores o IsiX põe imagens. Ele abre um exame com uma série em cada um.
    var imageScreens: Int { get }
    /// Quando o usuário clicou por último em uma série da lista de exames (a miniatura ou a linha dela).
    var seriesClickedAt: Date? { get }
    /// Guarda onde está cada janela de imagens, a série e o zoom dela.
    func keepLayout()
    /// Põe as janelas como em `keepLayout`, com a que mostra `focus` ativa. Falso se alguma janela apareceu depois ou se não há o que repor.
    func restoreLayout(focus: SeriesPlace?) -> Bool
    /// Põe as duas séries lado a lado, na área das imagens e na frente das outras janelas. Falso se não achou as janelas.
    @discardableResult func pair(_ current: SeriesPlace, with prior: SeriesPlace) -> Bool
    /// Abre o MPR da série que esta janela mostra, ou traz o que já está aberto. Falso se não conseguiu.
    func openPlanes(of place: SeriesPlace) -> Bool
    /// O mesmo, e o MPR continua na frente enquanto o IsiX ainda arruma as séries. Ele abre no monitor da série dele ou, se o laudo cobre esse
    /// monitor, no de `pointed`, a série em que se apontou.
    func showPlanes(of place: SeriesPlace, from pointed: SeriesPlace) -> Bool
    /// Faz `open`, que abre uma série, e deixa a janela nova atrás da de `place`, no lugar dela: a arrumação da tela não muda.
    func opening(behind place: SeriesPlace, _ open: () throws -> IsiXViewer) rethrows -> IsiXViewer
    /// As séries do monitor do MPR passam para a frente dele, cada uma no lugar em que está; `places` ficam na frente das outras, com a primeira ativa.
    func showSeries(_ places: [SeriesPlace])
    /// A imagem que está embaixo do ponteiro. `nil` se outra coisa está ali.
    var pointed: PointedImage? { get }
    /// A série de que foi feito o MPR que está na frente.
    var sourceInFront: SeriesPlace? { get }
    /// Põe os MPR destas duas séries lado a lado, na frente de tudo. Falso se não achou os dois.
    @discardableResult func pairPlanes(_ current: SeriesPlace, with prior: SeriesPlace) -> Bool
    /// Põe o MPR de `current` no lugar da série de que ele veio, ao lado da série `prior`, os dois na frente. Falso se não achou as janelas.
    /// `check` é chamado enquanto as janelas se acomodam: com o tamanho delas, o IsiX muda o das imagens.
    @discardableResult func pairPlanes(_ current: SeriesPlace, withSeries prior: SeriesPlace, check: @escaping @MainActor @Sendable () -> Void) -> Bool
    /// Quantos mm da cabeça cabem em um ponto da tela na janela desta série. `nil` se não há como saber.
    func scale(of place: SeriesPlace) -> Double?
    /// O MPR desta série está à vista: nenhuma série o cobre.
    func showsPlanes(of place: SeriesPlace) -> Bool
    /// O MPR que já estava aberto volta ao tamanho que tinha antes do par.
    func unpairPlanes()
    /// Fecha o MPR desta série, mesmo que o IsiX tenha acabado de abri-lo.
    func closePlanes(of place: SeriesPlace)
    /// Faz `arrange`, que arruma as séries, sem tirar da frente delas os MPR que as cobrem.
    func behindPlanes(_ arrange: () -> Void)
    /// Como o MPR desta série está na tela. `nil` se não há MPR dela.
    func screen(of place: SeriesPlace) -> PlanesOnScreen?
    func changePlanes(of place: SeriesPlace, _ change: PlanesChange)
    /// Troca a série da janela que mostra `place` por outra do mesmo exame. Falso se não conseguiu.
    func swap(_ place: SeriesPlace, to series: String) -> Bool
    /// Enquanto houver `handler`, ⌘→ (1) e ⌘← (-1) sobre as imagens vão para ele, e não para o IsiX.
    func captureSeriesKeys(_ handler: (@MainActor @Sendable (Int) -> Void)?)
    /// Enquanto houver `handler`, as teclas apertadas no MPR passam por ele, que diz se ficou com cada uma. O IsiX só entrega ao
    /// complemento as teclas das janelas de série.
    func captureReconstructionKeys(_ handler: (@MainActor @Sendable (KeyPress) -> Bool)?)
    /// Enquanto houver `handler`, as teclas ⌃⌥ de `GlobalKeys.commands` vão para ele (pelo código) com qualquer outro programa na
    /// frente. Com o IsiX na frente, elas são os atalhos de menu de sempre.
    func captureGlobalKeys(_ handler: (@MainActor @Sendable (UInt16) -> Void)?)
    /// Trava as séries dos exames à mostra para rolarem juntas a partir do corte em que estão, com o mesmo zoom.
    func lockSeries()
    /// Com as séries travadas, acerta a distância entre estas duas: indo `place` para o corte `slice`, a trava leva a outra ao `twin`.
    /// Falso se a trava está desligada.
    func keepTogether(_ place: SeriesPlace, at slice: Int, with other: SeriesPlace, at twin: Int) -> Bool
    /// Deixa livre, na parte da tela que o IsiX usa para as imagens, o lugar do painel fixo; `nil` devolve a escolha do usuário.
    /// Verdadeiro se a área mudou: as janelas abertas precisam ser arrumadas de novo.
    func makeRoom(beside panel: CGRect?) -> Bool
    /// Um exame abriu. Com as imagens em um monitor e o laudo em outro, as janelas do IsiX que vieram para a frente por cima do laudo, a lista
    /// de exames em geral, voltam para baixo dele.
    func uncoverReport()
    /// Fecha as janelas destes exames.
    func close(studies: Set<String>)
    /// Fecha a janela que mostra `place`.
    func close(_ place: SeriesPlace)
    /// Fecha os MPR que perderam a série: quando a janela dela passa a mostrar outra, o IsiX os deixa abertos, sem dono, e não os fecha mais, nem
    /// com o exame. `study`: todos os deste exame, que já saiu da tela; `nil`: só os que as séries cobrem, e os que estão à vista ficam.
    func closeLostPlanes(of study: String?)
    /// Antes de abrir séries: para o IsiX, as teclas do atalho deixam de estar apertadas.
    func releaseKeys()
    /// Pede ao IsiX que traga um exame do servidor `server`, sem abri-lo.
    func retrieve(_ study: String, from server: String)
    /// O que o IsiX sabe da transferência de um exame que vem do PACS; `nil` se nenhuma está em andamento.
    func transfer(of study: String) -> Transfer?
    /// Chama `handler` com o exame quando a transferência dele anda ou termina.
    func watchTransfers(_ handler: (@MainActor @Sendable (String) -> Void)?)
    /// O IsiX está trazendo exames do PACS sozinho, pela consulta automática dele.
    var fetchesAlone: Bool { get }
    /// O próximo exame da lista do IsiX, na ordem e com o filtro que estão na tela, que responde a `isWaiting`: de `study` para
    /// baixo e, sem nenhum, do começo da lista.
    func nextInList(after study: String, where isWaiting: (String) -> Bool) -> String?
    /// Volta ao programa que estava na frente antes do IsiX (o do laudo, em geral). Sem imagens na tela, a lista de exames fica
    /// aberta no IsiX, com o foco e com `next` marcado: Enter abre.
    func returnToPreviousApp(next: String?)
    /// A janela de imagem mais à frente é uma reconstrução (MPR ou CPR), e não a de uma série.
    var isReconstructionInFront: Bool { get }
    /// As letras que o usuário deu a ferramentas do IsiX.
    func keysTakenByIsiX() -> Set<String>
    /// A janela com este número (o de um evento de teclado).
    func window(number: Int) -> NSWindow?
    /// A lista de exames está na frente das imagens?
    var isDatabaseInFront: Bool { get }
    /// Um aviso ou uma pergunta do IsiX está na tela, à espera de resposta. Até lá ele não arruma janelas.
    var isAskingUser: Bool { get }
}

extension DeskManaging {
    func tile() { tile(focus: nil, order: []) }
}

@MainActor final class SilentDesk: DeskManaging {
    enum Request: Equatable { case tile, keep, restore, pair(SeriesPlace, SeriesPlace), openPlanes(SeriesPlace), showPlanes(SeriesPlace), openBehind(SeriesPlace), showSeries([SeriesPlace]), pairPlanes(SeriesPlace, SeriesPlace), pairSlices(SeriesPlace, SeriesPlace), unpairPlanes, closePlanes(SeriesPlace), planesOverSeries, changePlanes(SeriesPlace, PlanesChange), swap(SeriesPlace, String), lock, close(Set<String>), closeWindow(SeriesPlace), select(String), previousApp, retrieve(String, String) }
    var requests: [Request] = []
    var takenKeys: Set<String> = []
    /// Chamado ao fechar exames, para o teste tirar as janelas.
    var onClose: ((Set<String>) -> Void)?
    var seriesKeys: (@MainActor @Sendable (Int) -> Void)?
    /// Chamado ao trocar a série de uma janela; responde se conseguiu.
    var onSwap: ((SeriesPlace, String) -> Bool)?

    func tile(focus: SeriesPlace?, order: [SeriesPlace]) {
        requests.append(.tile)
        self.focus = focus
        self.order = order
    }

    var isAskingUser = false
    /// As janelas à mostra, para o teste dizer como estão.
    var onScreen: [SeriesPlace] = []
    var placesInReadingOrder: [SeriesPlace] { onScreen }
    var imageScreens = 1
    var seriesClickedAt: Date?
    /// A janela ativa e a ordem da última arrumação.
    var focus: SeriesPlace?
    var order: [SeriesPlace] = []
    func keepLayout() { requests.append(.keep) }
    func restoreLayout(focus: SeriesPlace?) -> Bool {
        requests.append(.restore)
        self.focus = focus
        return true
    }
    func pair(_ current: SeriesPlace, with prior: SeriesPlace) -> Bool { requests.append(.pair(current, prior)); return true }
    /// Chamado ao abrir o MPR de uma série; responde se conseguiu.
    var onOpenPlanes: ((SeriesPlace) -> Bool)?
    func openPlanes(of place: SeriesPlace) -> Bool { requests.append(.openPlanes(place)); return onOpenPlanes?(place) ?? false }
    func opening(behind place: SeriesPlace, _ open: () throws -> IsiXViewer) rethrows -> IsiXViewer {
        requests.append(.openBehind(place))
        return try open()
    }
    func showPlanes(of place: SeriesPlace, from pointed: SeriesPlace) -> Bool {
        requests.append(.showPlanes(place))
        isReconstructionInFront = onOpenPlanes?(place) ?? false
        return isReconstructionInFront
    }
    func showSeries(_ places: [SeriesPlace]) {
        requests.append(.showSeries(places))
        focus = places.first
        isReconstructionInFront = false
        planesInSight = nil
    }
    /// Onde o teste põe o ponteiro.
    var pointed: PointedImage?
    var sourceInFront: SeriesPlace?
    func pairPlanes(_ current: SeriesPlace, with prior: SeriesPlace) -> Bool { requests.append(.pairPlanes(current, prior)); return true }
    /// O MPR que está ao lado de uma série do outro exame.
    var planesInSight: SeriesPlace?
    /// Confere o tamanho das imagens do par, como o IsiX faria depois de arrumar as janelas.
    var onPaired: (@MainActor @Sendable () -> Void)?
    func pairPlanes(_ current: SeriesPlace, withSeries prior: SeriesPlace, check: @escaping @MainActor @Sendable () -> Void) -> Bool {
        requests.append(.pairSlices(current, prior))
        planesInSight = current
        onPaired = check
        return true
    }
    var scales: [SeriesPlace: Double] = [:]
    func scale(of place: SeriesPlace) -> Double? { scales[place] }
    func showsPlanes(of place: SeriesPlace) -> Bool { planesInSight == place }
    func unpairPlanes() { requests.append(.unpairPlanes); planesInSight = nil }
    /// Chamado ao fechar o MPR de uma série, para o teste tirar a janela.
    var onClosePlanes: ((SeriesPlace) -> Void)?
    func closePlanes(of place: SeriesPlace) { requests.append(.closePlanes(place)); onClosePlanes?(place) }
    func behindPlanes(_ arrange: () -> Void) {
        arrange()
        if isReconstructionInFront { requests.append(.planesOverSeries) }
    }
    /// Chamado ao mudar a imagem de um MPR.
    var onChangePlanes: ((SeriesPlace, PlanesChange) -> Void)?
    var screens: [SeriesPlace: PlanesOnScreen] = [:]
    func screen(of place: SeriesPlace) -> PlanesOnScreen? { screens[place] ?? PlanesOnScreen(window: [800, 800], widths: [400, 400, 400]) }
    func changePlanes(of place: SeriesPlace, _ change: PlanesChange) {
        requests.append(.changePlanes(place, change))
        onChangePlanes?(place, change)
    }
    func swap(_ place: SeriesPlace, to series: String) -> Bool { requests.append(.swap(place, series)); return onSwap?(place, series) ?? false }
    func captureSeriesKeys(_ handler: (@MainActor @Sendable (Int) -> Void)?) { seriesKeys = handler }

    var reconstructionKeys: (@MainActor @Sendable (KeyPress) -> Bool)?
    func captureReconstructionKeys(_ handler: (@MainActor @Sendable (KeyPress) -> Bool)?) { reconstructionKeys = handler }
    var globalKeys: (@MainActor @Sendable (UInt16) -> Void)?
    func captureGlobalKeys(_ handler: (@MainActor @Sendable (UInt16) -> Void)?) { globalKeys = handler }
    func lockSeries() { requests.append(.lock); isLocked = true }
    /// A trava entre os exames, que o usuário também liga e desliga.
    var isLocked = false
    /// Os últimos pares de cortes que a trava recebeu.
    var together: [[String: Int]] = []
    func keepTogether(_ place: SeriesPlace, at slice: Int, with other: SeriesPlace, at twin: Int) -> Bool {
        if isLocked { together.append([place.series: slice, other.series: twin]) }
        return isLocked
    }
    /// Quantas vezes o laudo foi descoberto.
    var uncovered = 0
    func uncoverReport() { uncovered += 1 }
    /// O lugar que ficou livre para o painel.
    var room: CGRect?
    func makeRoom(beside panel: CGRect?) -> Bool {
        defer { room = panel }
        return room != panel
    }
    func close(studies: Set<String>) { requests.append(.close(studies)); onClose?(studies) }
    /// Chamado ao fechar uma janela.
    var onCloseWindow: ((SeriesPlace) -> Void)?
    func close(_ place: SeriesPlace) { requests.append(.closeWindow(place)); onCloseWindow?(place) }
    /// Chamado ao fechar os MPR sem série; os de um exame, ou só os escondidos.
    var onCloseLostPlanes: ((String?) -> Void)?
    func closeLostPlanes(of study: String?) { onCloseLostPlanes?(study) }
    /// O usuário ainda está com as teclas do atalho apertadas.
    var holdsKeys = false
    func releaseKeys() { holdsKeys = false }
    func retrieve(_ study: String, from server: String) { requests.append(.retrieve(study, server)) }
    var transfers: [String: Transfer] = [:]
    var onTransfer: (@MainActor @Sendable (String) -> Void)?
    func transfer(of study: String) -> Transfer? { transfers[study] }
    func watchTransfers(_ handler: (@MainActor @Sendable (String) -> Void)?) { onTransfer = handler }
    var fetchesAlone = false
    var isReconstructionInFront = false
    /// Os exames da lista do IsiX, na ordem da tela.
    var list: [String] = []
    func nextInList(after study: String, where isWaiting: (String) -> Bool) -> String? {
        ListOrder.rows(after: list.firstIndex(of: study), count: list.count).map { list[$0] }.first(where: isWaiting)
    }
    func returnToPreviousApp(next: String?) { requests += (next.map { [.select($0)] } ?? []) + [.previousApp] }
    func keysTakenByIsiX() -> Set<String> { takenKeys }
    func window(number: Int) -> NSWindow? { nil }
    var isDatabaseInFront = false
}

@MainActor enum PresenterFactory {
    static func make() -> Presenting {
        #if canImport(AppKit)
        return AppKitPresenter()
        #else
        return SilentPresenter()
        #endif
    }

    /// Há quanto tempo a tecla que se trata agora foi apertada: com o Mac ocupado, ela espera na fila.
    static func keyAge() -> TimeInterval {
        #if canImport(AppKit)
        guard let event = NSApp.currentEvent, event.type == .keyDown else { return 0 }
        let age = ProcessInfo.processInfo.systemUptime - event.timestamp
        // Um evento sem hora, ou com outra contagem de tempo, conta como de agora.
        return (0...60).contains(age) ? age : 0
        #else
        return 0
        #endif
    }

    /// O macOS manda de novo, a cada instante, a tecla que continua apertada. Só vale durante o aviso da própria tecla.
    static func isRepeatedKey() -> Bool {
        #if canImport(AppKit)
        guard let event = NSApp.currentEvent, event.type == .keyDown else { return false }
        return event.isARepeat
        #else
        return false
        #endif
    }

    static func makeDesk() -> DeskManaging {
        #if canImport(AppKit)
        return AppKitDesk()
        #else
        return SilentDesk()
        #endif
    }
}
