//  NeuroLaudo — texto para o laudo: junta, por exame, a última frase de cada medida.
//
//  O usuário lauda por ditado no Laudite, com máscaras e frases prontas próprias; este
//  texto é para colar nelas, no formato das máscaras da clínica escolhida (ClinicStyle.swift).

import Foundation

/// Uma frase para o laudo e, se houver, um aviso para quem mediu, que fica fora do texto copiado.
struct ReportEntry: Equatable, Sendable {
    /// A ordem dos tipos é a ordem das frases no texto.
    enum Kind: Int, CaseIterable, Comparable, Sendable {
        case cobb, midline, hematoma, lesion, aspects, evans, callosalAngle, callosal, fazekas, gca, koedam, mta, volumetry, lesions, tonsils, nascet

        static func < (lhs: Kind, rhs: Kind) -> Bool { lhs.rawValue < rhs.rawValue }

        /// Nome curto, para o painel.
        var label: String {
            switch self {
            case .cobb: return "Cobb"
            case .midline: return "Linha média"
            case .hematoma: return "Hematoma"
            case .lesion: return "Lesão"
            case .aspects: return "ASPECTS"
            case .evans: return "Evans"
            case .callosalAngle: return "Ângulo caloso"
            case .callosal: return "Corpo caloso"
            case .fazekas: return "Fazekas"
            case .gca: return "GCA"
            case .koedam: return "Koedam"
            case .mta: return "MTA"
            case .volumetry: return "Volumetria"
            case .lesions: return "Lesões no FLAIR"
            case .tonsils: return "Tonsilas"
            case .nascet: return "Estenose (NASCET)"
            }
        }
    }

    var kind: Kind
    /// A frase neutra, usada quando não há versão no formato da clínica.
    var sentence: String
    var warning: String? = nil
    /// A frase no formato de cada clínica.
    var styled: [ClinicStyle: String] = [:]
    /// Distingue as frases do mesmo tipo: o número da lesão, o lado da carótida.
    var number = 0
    /// A frase com o número, para quando o exame tem mais de uma do mesmo tipo ("Lesão 1: medindo…").
    var numbered: [ClinicStyle: String] = [:]
    /// Só o resultado, para citar a mesma medida do exame anterior ("2,3 x 1,9 cm"). `nil`: medida que não se compara.
    var value: String? = nil
    /// Onde foi medida; só nas lesões e nas curvaturas.
    var place: MeasurePlace? = nil

    func sentence(for style: ClinicStyle) -> String { styled[style] ?? sentence }

    /// A frase seguida da mesma medida no exame anterior; `nil` se as duas não forem a mesma medida.
    func compared(with before: ReportEntry, on date: String?) -> ReportEntry? {
        guard kind == before.kind, number == before.number, let value = before.value else { return nil }
        let tail = " No exame " + (date.map { "de " + $0 } ?? "anterior") + ": \(value)."
        var both = self
        both.sentence += tail
        both.styled = styled.mapValues { $0 + tail }
        both.numbered = numbered.mapValues { $0 + tail }
        both.warning = [warning, before.warning.map { "No exame anterior: " + $0 }].compactMap { $0 }.joined(separator: "\n")
        if both.warning?.isEmpty == true { both.warning = nil }
        return both
    }
}

/// As frases de um exame: a última de cada tipo (e, nas lesões, de cada lesão). Medir de novo troca a anterior.
struct ReportBook: Equatable, Sendable {
    struct Key: Hashable, Sendable {
        var kind: ReportEntry.Kind
        var number: Int
    }

    private(set) var entries: [Key: ReportEntry] = [:]

    var isEmpty: Bool { entries.isEmpty }
    var ordered: [ReportEntry] {
        entries.values.sorted { $0.kind != $1.kind ? $0.kind < $1.kind : $0.number < $1.number }
    }
    /// Uma das frases do exame, com o número dela se houver outra do mesmo tipo.
    func sentence(_ entry: ReportEntry, for style: ClinicStyle) -> String {
        let isAlone = numbers(of: entry.kind).count < 2
        return (isAlone ? nil : entry.numbered[style]) ?? entry.sentence(for: style)
    }

    /// Os números das frases de um tipo.
    func numbers(of kind: ReportEntry.Kind) -> [Int] { entries.keys.filter { $0.kind == kind }.map(\.number).sorted() }

    /// O texto para colar: uma frase por linha, na ordem dos tipos, no formato da clínica.
    func text(for style: ClinicStyle) -> String { ordered.map { sentence($0, for: style) }.joined(separator: "\n") }
    var warnings: [String] { ordered.compactMap(\.warning) }

    mutating func record(_ entry: ReportEntry) { entries[Key(kind: entry.kind, number: entry.number)] = entry }
    /// Tira todas as frases de um tipo ou só a de um número.
    mutating func remove(_ kind: ReportEntry.Kind, number: Int? = nil) {
        entries = entries.filter { $0.key.kind != kind || (number != nil && $0.key.number != number) }
    }
}

/// As frases de vários exames, só na memória enquanto o IsiX está aberto: nada vai para o disco.
/// Guarda os exames usados por último, até `capacity`.
struct ReportStore: Sendable {
    static let capacity = 30

    private var books: [String: ReportBook] = [:]
    /// Exames do usado há mais tempo ao usado por último.
    private(set) var recent: [String] = []

    var lastStudy: String? { recent.last }

    func book(for study: String) -> ReportBook? { books[study] }

    mutating func record(_ entry: ReportEntry, study: String) {
        books[study, default: ReportBook()].record(entry)
        recent.removeAll { $0 == study }
        recent.append(study)
        while recent.count > Self.capacity { books[recent.removeFirst()] = nil }
    }

    mutating func remove(_ kind: ReportEntry.Kind, number: Int? = nil, study: String) {
        books[study]?.remove(kind, number: number)
        if books[study]?.isEmpty == true {
            books[study] = nil
            recent.removeAll { $0 == study }
        }
    }
}
