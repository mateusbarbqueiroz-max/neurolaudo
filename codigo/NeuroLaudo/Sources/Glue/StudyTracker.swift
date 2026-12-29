//  NeuroLaudo — lembra quais séries de cada exame já passaram pela tela e quantos exames foram concluídos no dia.

import Foundation
import IsiXPluginKit

/// Só na memória: nada disto vai para o disco.
struct StudyTracker: Sendable {
    static let capacity = 60

    private var seen: [String: Set<String>] = [:]
    private var order: [String] = []

    /// A série apareceu em alguma janela.
    mutating func saw(series: String, study: String) {
        if seen[study] == nil {
            order.append(study)
            if order.count > Self.capacity { seen[order.removeFirst()] = nil }
        }
        seen[study, default: []].insert(series)
    }

    /// A série só passou pela janela porque o IsiX abriu o exame por ela: ninguém a viu.
    mutating func forget(series: String, study: String) { seen[study]?.remove(series) }

    func seenSeries(of study: String) -> Set<String> { seen[study] ?? [] }
}

/// Os exames concluídos hoje: um número e a data, sem dados de paciente.
@MainActor struct DayCount {
    static let key = "NeuroLaudoConcluidosHoje"

    let store: SettingsStore
    var now: () -> Date = { Date() }

    private func day() -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: now())
    }

    var today: Int {
        let parts = (store.text(forKey: Self.key) ?? "").split(separator: " ")
        guard parts.count == 2, parts[0] == day() else { return 0 }
        return Int(parts[1]) ?? 0
    }

    func add() { store.set("\(day()) \(today + 1)", forKey: Self.key) }
}
