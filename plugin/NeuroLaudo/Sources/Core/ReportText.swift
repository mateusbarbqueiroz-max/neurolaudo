//  NeuroLaudo — texto para o laudo: junta, por exame, a última frase de cada medida.
//
//  O usuário lauda por ditado no Laudite, com máscaras e frases prontas próprias; este
//  texto é para colar nelas, no formato das máscaras da clínica escolhida (ClinicStyle.swift).

import Foundation

/// Uma frase para o laudo e, se houver, um aviso para quem mediu, que fica fora do texto copiado.
struct ReportEntry: Equatable, Sendable {
    /// A ordem dos tipos é a ordem das frases no texto.
    enum Kind: Int, CaseIterable, Comparable, Sendable {
        case midline, hematoma, lesion, aspects, evans, callosal, fazekas, gca, koedam, mta, volumetry, lesions, nascet

        static func < (lhs: Kind, rhs: Kind) -> Bool { lhs.rawValue < rhs.rawValue }
    }

    var kind: Kind
    /// A frase neutra, usada quando não há versão no formato da clínica.
    var sentence: String
    var warning: String? = nil
    /// A frase no formato de cada clínica.
    var styled: [ClinicStyle: String] = [:]
    /// Distingue as frases do mesmo tipo: o número da lesão, o lado da carótida.
    var number = 0

    func sentence(for style: ClinicStyle) -> String { styled[style] ?? sentence }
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
    /// O texto para colar: uma frase por linha, na ordem dos tipos, no formato da clínica.
    func text(for style: ClinicStyle) -> String { ordered.map { $0.sentence(for: style) }.joined(separator: "\n") }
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
