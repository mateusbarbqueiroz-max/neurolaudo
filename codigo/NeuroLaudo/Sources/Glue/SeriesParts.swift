//  NeuroLaudo — as séries que o IsiX guarda partidas em várias: os ecos, e o localizador que veio dentro da série dos cortes.
//
//  As partes têm o mesmo identificador. Por ele, do 6.1.9 em diante, o IsiX não abre nenhuma: é preciso dizer qual, pela chave dela.

import Foundation
import IsiXPluginKit

@MainActor enum SeriesParts {
    /// Uma série do banco: a parte que se lê, se ele a partiu, e o nome pelo qual o IsiX a abre.
    struct Stored {
        var series: IsiXSeries
        var id: String
    }

    /// As séries de um exame, cada uma uma vez só, na ordem em que o IsiX as dá.
    static func joined(_ records: [IsiXSeries], database: IsiXDatabase) -> [Stored] {
        var parts: [String: [IsiXSeries]] = [:], order: [String] = []
        for record in records {
            if parts[record.seriesInstanceUID] == nil { order.append(record.seriesInstanceUID) }
            parts[record.seriesInstanceUID, default: []].append(record)
        }
        return order.compactMap { uid in parts[uid].flatMap { main($0, database: database) } }
    }

    /// A série com este identificador; `nil` se o banco não a tem.
    static func find(_ uid: String, database: IsiXDatabase) throws -> Stored? {
        guard let one = try database.series(withInstanceUID: uid) else { return nil }
        let parts = try database.series(inStudy: one.studyInstanceUID).filter { $0.seriesInstanceUID == uid }
        return main(parts, database: database) ?? Stored(series: one, id: uid)
    }

    /// O nome pelo qual o IsiX abre a série com este identificador.
    static func id(of uid: String, database: IsiXDatabase) -> String { ((try? find(uid, database: database)) ?? nil)?.id ?? uid }

    /// Abre uma série. O IsiX às vezes desiste sem erro (falta de memória, um arquivo com defeito): isso também é não ter aberto.
    @discardableResult
    static func open(_ uid: String, database: IsiXDatabase) throws -> IsiXViewer {
        guard let viewer = try database.openViewer(forSeries: id(of: uid, database: database)) else {
            throw PluginFailure("O IsiX não abriu a série.")
        }
        return viewer
    }

    /// A parte que se lê: os cortes, e não o localizador, e o eco mais longo (o T2 ou T2*, e não a densidade de prótons). Entre iguais, a
    /// que tem mais imagens e a última que chegou: o exame recebido de novo com o nome corrigido fica guardado duas vezes.
    private static func main(_ parts: [IsiXSeries], database: IsiXDatabase) -> Stored? {
        guard parts.count > 1 else { return parts.first.map { Stored(series: $0, id: $0.seriesInstanceUID) } }
        let known = parts.map { part -> (stored: Stored, info: SeriesInfo) in
            let stored = Stored(series: part, id: part.databaseKey ?? part.seriesInstanceUID)
            return (stored, HeaderReader.info(stored, database: database))
        }
        let slices = known.filter { $0.info.imageCount > 0 && SeriesClassifier.classify($0.info) != .localizer }
        return (slices.isEmpty ? known : slices).max { one, other in
            let echoes = [one, other].map { $0.info.header?.echoTimeMS ?? 0 }
            if echoes[0] != echoes[1] { return echoes[0] < echoes[1] }
            if one.info.imageCount != other.info.imageCount { return one.info.imageCount < other.info.imageCount }
            return one.stored.id.compare(other.stored.id, options: .numeric) == .orderedAscending
        }?.stored
    }
}
