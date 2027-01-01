//  NeuroLaudo — comando que lista os nomes de exame e de série do banco do IsiX.
//
//  Para o NeuroLaudo aprender os nomes do serviço sem ninguém digitar: o médico
//  copia a lista e a manda a quem mantém o programa. Lê só descrições de exame e
//  de série; nome do paciente, identificadores, datas e números não entram.

import Foundation
import IsiXPluginKit

@MainActor enum SeriesNames {
    /// Exames lidos por modalidade, os mais recentes: 150 de cada bastam para ver as variações de nome de um serviço. O nome está no
    /// arquivo de cada série, e o IsiX fica parado enquanto se lê: a leitura para no tempo abaixo, com os exames que deu para ler.
    static let studiesPerModality = 150
    static let secondsPerModality = 6.0

    static func collect(database: IsiXDatabase, limit: Int = studiesPerModality) throws
        -> (entries: [CatalogEntry], studies: [CatalogStudy]) {
        var entries: [CatalogEntry] = []
        var studies: [CatalogStudy] = []
        for (code, _) in SeriesCatalog.modalities {
            let end = Date().addingTimeInterval(secondsPerModality)
            for study in try database.studies(matching: IsiXStudyQuery(modality: code, limit: limit)) {
                guard Date() < end else { break }
                let description = study.studyDescription ?? ""
                studies.append(CatalogStudy(modality: code, description: description))
                // Só imagens da modalidade, e nada que o próprio NeuroLaudo gravou.
                for series in try HeaderReader.series(inStudy: study.studyInstanceUID, database: database)
                where series.modality.uppercased() == code && !series.description.hasPrefix("NeuroLaudo") {
                    entries.append(CatalogEntry(modality: code, studyDescription: description, seriesDescription: series.description))
                }
            }
        }
        return (entries, studies)
    }

    static func outcome(database: IsiXDatabase) throws -> MeasureOutcome {
        let found = try collect(database: database)
        let text = SeriesCatalog.report(found.entries, studies: found.studies, limitPerModality: studiesPerModality)
        // Mesma contagem da lista: nomes iguais a menos de espaços e caixa contam uma vez.
        let names = SeriesCatalog.modalities.reduce(0) { total, modality in
            total + SeriesCatalog.counts(found.entries.filter { $0.modality == modality.code }.map(\.seriesDescription)).count
        }
        let read = { (code: String) in found.studies.filter { $0.modality == code }.count }
        PluginLog.note("nomes das séries: \(read("MR")) exame(s) de RM, \(read("CT")) de TC, \(names) nome(s) de série")
        return MeasureOutcome(title: "Nomes das séries", text: text, style: .window)
    }
}
