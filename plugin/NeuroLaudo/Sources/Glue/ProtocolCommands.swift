//  NeuroLaudo — protocolos de exibição e comparação com o exame anterior:
//  escolhe as séries pelo núcleo e pede ao IsiX que as abra, na ordem.

import Foundation
import IsiXPluginKit

extension PatientIdentity {
    init(_ s: IsiXStudy) { self.init(id: s.patientID ?? "", name: s.patientName ?? "", birthDate: s.patientBirthDate) }
}

extension StudyInfo {
    init(_ s: IsiXStudy) {
        self.init(uid: s.studyInstanceUID, date: s.studyDate, modalities: s.modalities, description: s.studyDescription)
    }
}

/// O que foi aberto de um exame.
struct ArrangedExam: Sendable {
    var title: String
    /// Os nomes das séries abertas.
    var opened: [String] = []
    /// O que o protocolo pede e o exame não tem.
    var missing: [String] = []
    /// As séries que o IsiX não conseguiu abrir.
    var unopened: [String] = []
    /// A resposta a quem pediu para abrir, quando não é a lista das séries.
    var text: String?
    /// A série cuja janela deve ficar ativa.
    var focus: String?
    /// Em quantas partes o exame se divide (a coluna, em blocos de cortes axiais). Só uma delas está na tela.
    var parts = 1
    /// As séries que abriram quando nenhuma outra do exame era lida (`uid`).
    var atStart: [String] = []

    var outcome: MeasureOutcome {
        let said = [text ?? "Séries abertas: " + opened.joined(separator: "; ") + ".", missingText, text == nil ? partsText : ""].filter { !$0.isEmpty }
        return MeasureOutcome(title: title, text: said.joined(separator: " "), copyText: "")
    }

    /// O que as janelas não mostram: que o exame continua.
    var partsText: String { parts > 1 ? "Exame em \(parts) partes: K passa para a \(parts == 2 ? "outra" : "próxima")." : "" }

    /// O que falta na tela, por não existir no exame ou por não ter aberto.
    var missingText: String {
        [missing.isEmpty ? "" : "Não encontrei: " + missing.joined(separator: ", ") + ".",
         unopened.isEmpty ? "" : "O IsiX não abriu: " + unopened.joined(separator: "; ") + "."].filter { !$0.isEmpty }.joined(separator: " ")
    }
}

@MainActor enum ProtocolCommands {
    /// O estudo do comando: o do visualizador da frente ou, sem visualizador, o selecionado na lista de exames.
    /// Com a lista na frente (`listFirst`), vale primeiro o que está selecionado nela.
    static func targetStudyUID(viewer: IsiXViewer?, database: IsiXDatabase, listFirst: Bool = false) throws -> String {
        func selected() throws -> String? {
            let selection = try database.selection()
            return selection.studies.first?.studyInstanceUID ?? selection.series.first?.studyInstanceUID
        }
        if listFirst, let uid = try selected() { return uid }
        if let viewer, viewer.isOpen, let uid = try viewer.series().studyInstanceUID, !uid.isEmpty { return uid }
        if let uid = try selected() { return uid }
        throw PluginFailure("Selecione um exame na lista ou abra uma série dele.")
    }

    /// As séries que já estão abertas em algum visualizador.
    static func openSeriesUIDs(_ context: IsiXPluginContext) -> Set<String> {
        let viewers = (try? context.openViewers()) ?? []
        return Set(viewers.compactMap { try? $0.series().seriesInstanceUID })
    }

    /// Modalidades que não são imagem para ler: laudos estruturados, marcações, registros.
    static let nonImageModalities: Set<String> = ["SR", "PR", "KO", "SEG", "DOC", "REG", "RTSTRUCT", "RTPLAN", "RTDOSE"]

    /// Abre um exame que acabou de chegar: pelo protocolo de neuro, se ele
    /// reconhecer o exame; senão, a primeira série de imagens, para que o exame
    /// abra de qualquer modo.
    @discardableResult
    static func openArrived(studyUID: String, context: IsiXPluginContext, store: SettingsStore? = nil) throws -> ArrangedExam {
        let database = try context.database()
        let before = openSeriesUIDs(context)
        let title = "Exame recebido"
        let applied = try? apply(context: context, studyUID: studyUID, onlyRecognized: true, store: store)
        let now = openSeriesUIDs(context)
        let opened = now.subtracting(before)
        let series = try HeaderReader.series(inStudy: studyUID, database: database)
        // Se o protocolo abriu alguma série, mesmo falhando depois em outra, o exame já está aberto.
        if applied != nil || !opened.isEmpty {
            return ArrangedExam(title: title, opened: series.filter { opened.contains($0.uid) }.map(\.description),
                                missing: applied?.missing ?? [], unopened: applied?.unopened ?? [], focus: applied?.focus, atStart: Array(opened))
        }
        if series.contains(where: { now.contains($0.uid) }) { return ArrangedExam(title: title) }
        guard let first = firstSeries(series) else { return ArrangedExam(title: title) }
        try SeriesParts.open(first.uid, database: database)
        return ArrangedExam(title: title, opened: [first.description])
    }

    /// A primeira série de imagens de um exame.
    static func firstSeries(_ series: [SeriesInfo]) -> SeriesInfo? {
        series.filter { $0.imageCount > 0 }.min { ($0.seriesNumber ?? Int.max) < ($1.seriesNumber ?? Int.max) }
    }

    /// O exame tem alguma série de imagens neste Mac? Um relatório de dose não conta.
    static func hasImages(_ study: String, database: IsiXDatabase) -> Bool {
        ((try? database.series(inStudy: study)) ?? []).contains {
            $0.imageCount > 0 && !nonImageModalities.contains(($0.modality ?? "").uppercased())
        }
    }

    /// Quantas séries sem posição no protocolo abrem de cada vez.
    static let extraSeriesAtOnce = 4

    /// Abre as séries de um exame, na ordem do protocolo da região dele. Chamado de novo com tudo aberto, passa à
    /// próxima parte do exame (outro bloco de cortes axiais da coluna), à próxima região e, depois, às séries que nenhum protocolo pediu.
    ///
    /// `onlyRecognized`: lança em vez de abrir séries que nenhum protocolo de neuro pediu.
    /// `leftSelected`: por estas séries o IsiX pode ter aberto o exame sem ninguém as escolher.
    /// `seen`: séries que já passaram pela tela; fora do protocolo, essas não abrem de novo.
    /// `store`: onde está a arrumação que o usuário guardou.
    /// `swap`: troca a série de uma janela. O IsiX abre um exame pela primeira série, que em geral é o localizador: a
    /// janela dele recebe a primeira série do protocolo, em vez de ocupar um lugar na tela.
    /// `turn`: passa a janela de uma série já vista à da outra parte do exame ou, sem equivalente, a fecha.
    static func apply(context: IsiXPluginContext, studyUID: String, onlyRecognized: Bool = false, leftSelected: Set<String> = [],
                      seen: Set<String> = [], store: SettingsStore? = nil, swap: ((SeriesPlace, String) -> Bool)? = nil,
                      turn: ((SeriesPlace, String?) -> Bool)? = nil) throws -> ArrangedExam {
        let database = try context.database(), (series, protocols) = try protocols(of: studyUID, database: database)
        if protocols.isEmpty, onlyRecognized {
            throw PluginFailure("Não reconheci este exame como um dos de neuro.")
        }
        let alreadyOpen = openSeriesUIDs(context)
        // As séries pelas quais o IsiX abriu o exame (uma, ou uma por monitor de imagens) ninguém escolheu.
        let atOnce = series.filter { alreadyOpen.contains($0.uid) }.count
        let unasked = Set(!onlyRecognized ? [] : series.filter {
            alreadyOpen.contains($0.uid) && (leftSelected.contains($0.uid) || isFirst($0, of: series, among: atOnce))
        }.map(\.uid))
        // Elas não dizem em que parte do exame se quer começar.
        let chosen = alreadyOpen.subtracting(unasked)
        let exam = protocols.map { proto in
            (proto: proto, parts: NeuroProtocols.parts(proto, from: series).map { $0.arranged(by: store?.arrangement(of: proto)) })
        }
        for (proto, parts) in exam {
            let here = current(parts, open: chosen)
            guard let index = next(parts, after: here, open: alreadyOpen, seen: seen) else { continue }
            if let here, here != index { return try turnPage(to: index, of: parts, proto, study: studyUID, open: alreadyOpen, database, turn) }
            let selection = parts[index]
            let toOpen = selection.series.filter { !alreadyOpen.contains($0.uid) }
            guard let first = toOpen.first else { continue }
            // As janelas que mostram o que nem o protocolo nem o usuário querem ver passam às primeiras séries por abrir.
            let givers = series.filter { one in
                guard alreadyOpen.contains(one.uid) else { return false }
                if one.imageCount <= 1 || SeriesClassifier.classify(one) == .localizer { return true }
                return unasked.contains(one.uid) && !selection.series.contains { $0.uid == one.uid }
            }.map(\.uid)
            var waiting = toOpen[...]
            for giver in givers {
                guard let next = waiting.first else { break }
                if swap?(SeriesPlace(study: studyUID, series: giver), next.uid) == true { waiting.removeFirst() }
            }
            let unopened = try open(waiting, database, isFirstOpen: waiting.count < toOpen.count)
            let opened = toOpen.filter { item in !unopened.contains { $0.uid == item.uid } }
            PluginLog.note("protocolo \(proto.id): \(opened.count) série(s) aberta(s), \(selection.missing.count) posição(ões) sem série")
            // Quem pede mais séries vai para a primeira das novas. Quem abre um exame começa na primeira janela ou, se escolheu
            // por qual série abrir, continua nela.
            let asked = series.first { alreadyOpen.contains($0.uid) && !unasked.contains($0.uid) && !givers.contains($0.uid) }
            let focus = onlyRecognized ? asked?.uid ?? selection.series[0].uid : first.uid
            let isStart = onlyRecognized || !series.contains { alreadyOpen.contains($0.uid) && !givers.contains($0.uid) }
            return ArrangedExam(title: proto.title, opened: opened.map(\.description), missing: selection.missing,
                                unopened: unopened.map(\.description), focus: focus, parts: parts.count, atStart: isStart ? opened.map(\.uid) : [])
        }
        if onlyRecognized { throw PluginFailure("As séries do protocolo já estão abertas.") }
        // Nada do protocolo por abrir (ou exame de outra região): as séries que faltam ver.
        let rest = unopened(series, open: alreadyOpen.union(seen))
        let title = protocols.first?.title ?? "Séries do exame"
        guard !rest.isEmpty else {
            // Tudo já foi visto: um exame em partes volta à primeira.
            for (proto, parts) in exam where parts.count > 1 {
                guard let here = current(parts, open: alreadyOpen) else { continue }
                return try turnPage(to: (here + 1) % parts.count, of: parts, proto, study: studyUID, open: alreadyOpen, database, turn)
            }
            return ArrangedExam(title: title, text: "Todas as séries deste exame já foram abertas.")
        }
        let next = Array(rest.prefix(extraSeriesAtOnce))
        let unopened = try open(next[...], database), opened = next.filter { item in !unopened.contains { $0.uid == item.uid } }
        PluginLog.note("protocolo: \(opened.count) série(s) fora do protocolo aberta(s), \(rest.count - next.count) por abrir")
        let more = rest.count > next.count ? " Repita o comando para as \(rest.count - next.count) restantes." : ""
        return ArrangedExam(title: title, opened: opened.map(\.description), unopened: unopened.map(\.description),
                            text: "Outras séries abertas: " + opened.map(\.description).joined(separator: "; ") + "." + more, focus: opened.first?.uid)
    }

    // MARK: exame em partes

    /// As séries que só esta parte do exame tem.
    private static func own(_ parts: [ProtocolSelection], _ index: Int) -> Set<String> {
        Set(parts[index].series.map(\.uid)).subtracting(parts.indices.filter { $0 != index }.flatMap { parts[$0].series.map(\.uid) })
    }

    /// A parte que está na tela: a que tem mais séries só dela abertas; `nil` se nenhuma tem.
    private static func current(_ parts: [ProtocolSelection], open: Set<String>) -> Int? {
        let counts = parts.indices.map { own(parts, $0).intersection(open).count }
        return counts.max().flatMap { $0 > 0 ? counts.firstIndex(of: $0) : nil }
    }

    /// A parte a abrir: a que está na tela, se lhe falta uma série nunca vista; senão, a próxima ainda não vista. `nil` se todas já foram.
    private static func next(_ parts: [ProtocolSelection], after here: Int?, open: Set<String>, seen: Set<String>) -> Int? {
        guard parts.count > 1 else { return parts[0].series.contains { !open.contains($0.uid) } ? 0 : nil }
        let known = open.union(seen)
        guard let here else { return parts.firstIndex { !$0.series.allSatisfy { known.contains($0.uid) } } ?? 0 }
        if !parts[here].series.allSatisfy({ known.contains($0.uid) }) { return here }
        return (1..<parts.count).map { (here + $0) % parts.count }.first { !own(parts, $0).isSubset(of: known) }
    }

    /// Passa a tela a outra parte do exame: cada janela troca a série dela pela do outro trecho e, se não há equivalente, fecha.
    private static func turnPage(to index: Int, of parts: [ProtocolSelection], _ proto: NeuroProtocol, study: String, open alreadyOpen: Set<String>,
                                 _ database: IsiXDatabase, _ turn: ((SeriesPlace, String?) -> Bool)?) throws -> ArrangedExam {
        let target = parts[index], wanted = Set(target.series.map(\.uid))
        var leaving: [(label: String, series: String)] = []
        for (label, one) in parts.flatMap({ zip($0.labels, $0.series) })
        where alreadyOpen.contains(one.uid) && !wanted.contains(one.uid) && !leaving.contains(where: { $0.series == one.uid }) {
            leaving.append((label, one.uid))
        }
        let new = zip(target.labels, target.series).filter { !alreadyOpen.contains($0.1.uid) }
        var toOpen: [SeriesInfo] = []
        for (label, one) in new {
            if let place = leaving.firstIndex(where: { $0.label == label }),
               turn?(SeriesPlace(study: study, series: leaving[place].series), one.uid) == true {
                leaving.remove(at: place)
            } else {
                toOpen.append(one)
            }
        }
        let unopened = try open(toOpen[...], database, isFirstOpen: toOpen.count < new.count)
        for old in leaving { _ = turn?(SeriesPlace(study: study, series: old.series), nil) }
        let opened = new.map(\.1).filter { item in !unopened.contains { $0.uid == item.uid } }
        let mine = own(parts, index), shown = opened.isEmpty ? target.series.filter { mine.contains($0.uid) } : opened
        PluginLog.note("protocolo \(proto.id): parte \(index + 1) de \(parts.count), \(new.count - toOpen.count) janela(s) trocada(s), "
            + "\(toOpen.count - unopened.count) aberta(s), \(leaving.count) fechada(s)")
        return ArrangedExam(title: proto.title, opened: opened.map(\.description), unopened: unopened.map(\.description),
                            text: "Parte \(index + 1) de \(parts.count): " + shown.map(\.description).joined(separator: "; ") + ".",
                            focus: (shown.first ?? target.series[0]).uid, parts: parts.count)
    }

    /// Abre estas séries e devolve as que o IsiX não abriu: uma série com defeito não impede as outras. Se nenhuma abre, e
    /// nenhuma outra do pedido está aberta (`isFirstOpen`), vale o erro dele.
    private static func open(_ series: ArraySlice<SeriesInfo>, _ database: IsiXDatabase, isFirstOpen: Bool = false) throws -> [SeriesInfo] {
        var unopened: [SeriesInfo] = [], problem: Error?
        for item in series {
            do {
                try SeriesParts.open(item.uid, database: database)
            } catch {
                unopened.append(item)
                problem = error
                PluginLog.note("série que não abriu: \(NeuroLaudoPlugin.describe(error))")
            }
        }
        if let problem, unopened.count == series.count, !isFirstOpen { throw problem }
        return unopened
    }

    /// É por estas séries que o IsiX abre o exame quando ninguém escolhe outra: as `count` de menor número, fora os localizadores.
    private static func isFirst(_ one: SeriesInfo, of series: [SeriesInfo], among count: Int) -> Bool {
        guard let number = one.seriesNumber else { return false }
        return unopened(series, open: [one.uid]).filter { ($0.seriesNumber ?? Int.max) < number }.count < count
    }

    /// A ordem das janelas de um exame: as séries do protocolo de cada região e depois as outras, pelo número. É a mesma seja
    /// qual for a série pela qual o exame abriu, para cada sequência ficar sempre no mesmo lugar.
    static func order(of study: String, database: IsiXDatabase, store: SettingsStore?) throws -> [SeriesPlace] {
        let (series, protocols) = try protocols(of: study, database: database)
        var order: [String] = []
        for proto in protocols {
            let factory = NeuroProtocols.parts(proto, from: series)
            for parts in [factory.map { $0.arranged(by: store?.arrangement(of: proto)) }, factory] {
                // As da mesma posição ficam juntas: de uma parte do exame para outra, cada sequência continua no lugar dela.
                var labels = parts.max { $0.labels.count < $1.labels.count }?.labels ?? []
                for label in parts.flatMap(\.labels) where !labels.contains(label) { labels.append(label) }
                for uid in labels.flatMap({ label in parts.compactMap { part in part.labels.firstIndex(of: label).map { part.series[$0].uid } } })
                where !order.contains(uid) { order.append(uid) }
            }
        }
        order += unopened(series, open: Set(order)).map(\.uid)
        return order.map { SeriesPlace(study: study, series: $0) }
    }

    private static func protocols(of study: String, database: IsiXDatabase) throws -> ([SeriesInfo], [NeuroProtocol]) {
        let series = try HeaderReader.series(inStudy: study, database: database)
        let protocols = NeuroProtocols.protocolsFor(study: try database.study(withInstanceUID: study)?.studyDescription, series: series)
        return (protocols.contains { $0.region == .spine } ? HeaderReader.measured(series, database: database) : series, protocols)
    }

    /// Guarda quais séries do exame estão na tela (`onScreen`, na ordem de leitura das janelas) para os próximos exames do mesmo
    /// tipo. Se já é o que está guardado, volta à arrumação de fábrica.
    static func saveArrangement(of study: String, onScreen: [String], database: IsiXDatabase, store: SettingsStore) throws -> MeasureOutcome {
        let (series, protocols) = try protocols(of: study, database: database)
        for proto in protocols {
            let parts = NeuroProtocols.parts(proto, from: series), factory = parts[current(parts, open: Set(onScreen)) ?? 0]
            var labels: [String] = []
            for uid in onScreen {
                var label = factory.series.firstIndex { $0.uid == uid }.map { factory.labels[$0] }
                if label == nil, let one = series.first(where: { $0.uid == uid }) {
                    // Outra série do mesmo tipo, no lugar da que o protocolo escolheria.
                    label = proto.slots.first { $0.kindIndex(of: one) != nil && !labels.contains($0.label) }?.label
                }
                if let label, !labels.contains(label) { labels.append(label) }
            }
            guard !labels.isEmpty else { continue }
            let before = store.arrangement(of: proto)
            let new = SavedArrangement.from(labels, available: factory.labels, before: before)
            let isBack = new == before
            store.set(isBack ? "" : new.text, forKey: SavedArrangement.key(proto.id))
            PluginLog.note("arrumação de \(proto.id): \(isBack ? "de fábrica" : "\(labels.count) posição(ões) guardada(s)")")
            let left = factory.labels.filter { !labels.contains($0) }
            let text = isBack ? "De volta à arrumação de fábrica: \(factory.labels.joined(separator: ", "))."
                : "Os próximos abrem assim: \(labels.joined(separator: ", "))." + (left.isEmpty ? "" : " K abre o resto: \(left.joined(separator: ", ")).")
                    + "\nN O de novo volta à arrumação de fábrica."
            return MeasureOutcome(title: proto.title.replacingOccurrences(of: "Protocolo: ", with: ""), text: text, copyText: "")
        }
        throw PluginFailure("Nenhuma janela mostra uma série do protocolo deste exame.")
    }

    /// As séries de imagem do exame que não estão em `open`, na ordem dos números. Localizadores, telas de dose e
    /// capturas ficam de fora.
    static func unopened(_ series: [SeriesInfo], open: Set<String>) -> [SeriesInfo] {
        series
            .filter { $0.imageCount > 1 && ["MR", "CT"].contains($0.modality.uppercased()) && !open.contains($0.uid)
                && SeriesClassifier.classify($0) != .localizer }
            .sorted { ($0.seriesNumber ?? Int.max) < ($1.seriesNumber ?? Int.max) }
    }

    /// As que mostram algo ainda não visto: das que não foram abertas, sem as que só repetem outra já vista.
    static func missed(_ series: [SeriesInfo], seen: Set<String>) -> [SeriesInfo] {
        let looks = Set(series.filter { seen.contains($0.uid) }.compactMap(SeriesLook.init))
        return unopened(series, open: seen).filter { one in SeriesLook(one).map { !looks.contains($0) } ?? true }
    }
}

extension SettingsStore {
    /// A arrumação que o usuário guardou para este protocolo.
    func arrangement(of proto: NeuroProtocol) -> SavedArrangement? {
        text(forKey: SavedArrangement.key(proto.id)).flatMap(SavedArrangement.init(text:))
    }
}
