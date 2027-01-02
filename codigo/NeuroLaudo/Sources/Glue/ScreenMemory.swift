//  NeuroLaudo — o que cada janela mostra e o que saiu da tela, para trazer um exame de volta como estava.
//
//  Um link do PACS fecha todas as janelas do IsiX antes de abrir o exame pedido, inclusive as do exame que se lia.

import Foundation
import IsiXPluginKit

/// Só na memória, e só identificadores: nada disto vai para o disco.
struct ScreenMemory: Sendable {
    /// Uma janela: a série e o último corte de que o IsiX avisou.
    struct Shown: Sendable, Equatable {
        var place: SeriesPlace
        var slice: Int?
    }

    /// Um exame que saiu da tela.
    struct Gone: Sendable {
        var study: String
        var windows: [Shown]
        var at: Date
        /// A série da janela em que o usuário estava.
        var focus: SeriesPlace?
        /// Era o exame que se lia, e não outro aberto ao lado dele.
        var isMain: Bool
    }

    /// Como um exame entrou na tela.
    private struct Entry {
        /// Os exames que se liam e saíram para ele entrar.
        var replaced: Set<String>
        /// Ele mesmo tinha acabado de sair: foi pedido de novo.
        var isRepeat: Bool
        /// Como ele estava ao sair da tela da última vez.
        var last: Gone?
    }

    /// Exames que saíram da tela neste intervalo saíram juntos.
    static let togetherSeconds: TimeInterval = 10
    /// As janelas de um exame que sai fecham uma logo depois da outra, pelo IsiX ou por ⌘W repetido. A que o usuário fechou por si e
    /// ficou fechada enquanto ele lia as outras não fazia mais parte do exame.
    static let closingSeconds: TimeInterval = 3
    /// Entre o IsiX fechar um exame e terminar de carregar o do link, com folga para uma série grande.
    static let replacedSeconds: TimeInterval = 30
    /// Ao fechar tudo, o IsiX esconde as janelas uma a uma, e cada uma passa pela frente por um instante. Só conta como janela
    /// em que se lia a que já estava na frente este tempo antes; ir até o PACS e clicar leva mais do que isso.
    static let passingSeconds: TimeInterval = 1
    static let capacity = 12

    private var windows: [IsiXViewerID: Shown] = [:]
    private var closed: [(id: IsiXViewerID, shown: Shown, at: Date)] = []
    /// Os exames que saíram da tela, do mais antigo ao último.
    private(set) var gone: [Gone] = []
    private var entries: [String: Entry] = [:]
    /// As janelas que faltam voltar de um exame que só voltou em parte, para a comparação.
    private var rest: [String: [Shown]] = [:]
    /// Exames concluídos: não voltam sozinhos.
    private var concluded: Set<String> = []
    /// Exames abertos só para comparar: ao saírem da tela, não contam como exame que se lia.
    private var aside: Set<String> = []
    /// As janelas em que o usuário esteve, da mais antiga à de agora, e o exame que se lia em cada uma.
    private var fronts: [(id: IsiXViewerID, study: String?, since: Date)] = []

    /// Os exames à mostra.
    var studies: Set<String> { Set(windows.values.map(\.place.study)) }

    func studies(besides id: IsiXViewerID) -> Set<String> { Set(windows.filter { $0.key != id }.values.map(\.place.study)) }

    /// A janela já carregou esta série?
    func shows(_ place: SeriesPlace, in id: IsiXViewerID) -> Bool { windows[id]?.place == place }

    // MARK: o que acontece na tela

    /// A janela passou a mostrar `place`. Devolve o exame que ela mostrava, se mostrava algum.
    mutating func show(_ place: SeriesPlace, in id: IsiXViewerID, at time: Date) -> String? {
        let before = windows[id]?.place
        guard before != place else { return place.study }
        if let before, before.study != place.study { close(id, at: time) }
        if !studies.contains(place.study) {
            let recent = gone.filter { $0.study != place.study && time.timeIntervalSince($0.at) <= Self.replacedSeconds }
            entries[place.study] = Entry(
                replaced: Set(recent.map(\.study)).subtracting(concluded),
                isRepeat: closed.contains { $0.shown.place.study == place.study && time.timeIntervalSince($0.at) <= Self.replacedSeconds },
                last: gone.last { $0.study == place.study })
            gone.removeAll { $0.study == place.study }
            concluded.remove(place.study)
        }
        windows[id] = Shown(place: place)
        // De volta à tela, a série não conta mais como uma das que saíram.
        closed.removeAll { $0.shown.place == place }
        return before?.study
    }

    mutating func moved(to slice: Int, in id: IsiXViewerID) { windows[id]?.slice = slice }

    /// A janela em que o usuário está. Com o par do U na tela, `study` é o exame atual, mesmo na janela do anterior.
    /// `isCertain`: não é uma que só passou pela frente; ele deu um comando nela, ou o complemento a pôs ali.
    mutating func focus(on id: IsiXViewerID, reading study: String?, at time: Date, isCertain: Bool) {
        if let last = fronts.last, last.id == id {
            fronts[fronts.count - 1] = (id, study, isCertain ? .distantPast : last.since)
        } else if isCertain {
            fronts = [(id, study, .distantPast)]
        } else {
            // De todas as que passaram pela frente há pouco, sobra a última em que ele ficou.
            let left = fronts.last { time.timeIntervalSince($0.since) >= Self.passingSeconds }?.since
            fronts = fronts.filter { item in left.map { item.since >= $0 } ?? true } + [(id, study, time)]
        }
    }

    /// A janela fechou. Devolve o exame dela.
    @discardableResult
    mutating func close(_ id: IsiXViewerID, at time: Date) -> String? {
        guard let shown = windows.removeValue(forKey: id) else { return nil }
        let study = shown.place.study
        closed = closed.filter { time.timeIntervalSince($0.at) <= Self.replacedSeconds } + [(id, shown, time)]
        guard !studies.contains(study) else { return study }
        entries[study] = nil
        let whole = rest.removeValue(forKey: study)
        guard aside.remove(study) == nil else { return study }
        var last: [(id: IsiXViewerID, shown: Shown, at: Date)] = [], start = time
        for item in closed.reversed() where item.shown.place.study == study {
            guard start.timeIntervalSince(item.at) <= Self.closingSeconds else { break }
            last.insert(item, at: 0)
            start = item.at
        }
        let front = fronts.last { start.timeIntervalSince($0.since) >= Self.passingSeconds } ?? fronts.last
        let left = last.map(\.shown), focus = last.last { $0.id == front?.id }?.shown.place ?? (left.count == 1 ? left[0].place : nil)
        gone.removeAll { $0.study == study }
        gone.append(Gone(study: study, windows: whole?.map { item in left.last { $0.place == item.place } ?? item } ?? left, at: time,
                         focus: focus, isMain: front?.study == study))
        gone.removeFirst(max(0, gone.count - Self.capacity))
        return study
    }

    // MARK: o que os comandos dizem

    /// O exame foi concluído: não volta sozinho ao lado de outro.
    mutating func conclude(_ studies: Set<String>) { concluded.formUnion(studies) }

    /// O exame entrou na tela só para comparar.
    mutating func openedAside(_ study: String) { aside.insert(study) }

    /// O exame volta por enquanto só em parte: as outras janelas ficam guardadas.
    mutating func bringsPart(of exam: Gone) { rest[exam.study] = exam.windows }

    /// As janelas guardadas por `bringsPart`; quem as pede vai abri-las.
    mutating func takeRest(of study: String) -> [Shown]? { rest.removeValue(forKey: study) }

    // MARK: perguntas

    func gone(_ study: String) -> Gone? { gone.last { $0.study == study } }

    /// O exame a trazer de volta: o último que saiu; dos que saíram juntos, o que se lia.
    func latest(where isKnown: (String) -> Bool) -> Gone? {
        let known = gone.filter { isKnown($0.study) }
        guard let last = known.last else { return nil }
        return known.last { $0.isMain && last.at.timeIntervalSince($0.at) <= Self.togetherSeconds } ?? last
    }

    /// Os exames que se liam e saíram da tela para `study` entrar.
    func replaced(by study: String) -> Set<String> { entries[study]?.replaced ?? [] }

    /// Como um exame que está na tela de novo estava ao sair dela.
    func lastVisit(of study: String) -> Gone? { entries[study]?.last }

    /// O exame acabara de sair da tela quando foi aberto.
    func isRepeat(_ study: String) -> Bool { entries[study]?.isRepeat ?? false }
}
