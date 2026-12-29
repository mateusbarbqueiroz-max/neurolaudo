//  NeuroLaudo — protocolos de exibição e comparação com o exame anterior:
//  escolhe as séries pelo núcleo e pede ao IsiX que as abra, na ordem.

import Foundation
import IsiXPluginKit

extension SeriesInfo {
    init(_ s: IsiXSeries) {
        self.init(uid: s.seriesInstanceUID, description: s.seriesDescription ?? "", modality: s.modality ?? "",
                  imageCount: s.imageCount, seriesNumber: s.seriesNumber)
    }
}

extension StudyInfo {
    init(_ s: IsiXStudy) {
        self.init(uid: s.studyInstanceUID, date: s.studyDate, modalities: s.modalities, description: s.studyDescription)
    }
}

@MainActor enum ProtocolCommands {
    /// O estudo do comando: o do visualizador da frente ou, sem visualizador, o
    /// selecionado na janela do banco de dados.
    static func targetStudyUID(viewer: IsiXViewer?, database: IsiXDatabase) throws -> String {
        if let viewer, viewer.isOpen, let uid = try viewer.series().studyInstanceUID, !uid.isEmpty {
            return uid
        }
        let selection = try database.selection()
        if let study = selection.studies.first { return study.studyInstanceUID }
        if let series = selection.series.first { return series.studyInstanceUID }
        throw PluginFailure("Selecione um exame na lista do banco de dados ou abra uma série dele.")
    }

    /// As séries que já estão abertas em algum visualizador.
    static func openSeriesUIDs(_ context: IsiXPluginContext) -> Set<String> {
        let viewers = (try? context.openViewers()) ?? []
        return Set(viewers.compactMap { try? $0.series().seriesInstanceUID })
    }

    /// Abre as séries do exame do comando, na ordem do protocolo da região dele.
    static func apply(context: IsiXPluginContext, viewer: IsiXViewer?) throws -> MeasureOutcome {
        let studyUID = try targetStudyUID(viewer: viewer, database: try context.database())
        return try apply(context: context, studyUID: studyUID)
    }

    /// Modalidades que não são imagem para ler: laudos estruturados, marcações, registros.
    static let nonImageModalities: Set<String> = ["SR", "PR", "KO", "SEG", "DOC", "REG", "RTSTRUCT", "RTPLAN", "RTDOSE"]

    /// Abre um exame que acabou de chegar: pelo protocolo de neuro, se ele
    /// reconhecer o exame; senão, a primeira série de imagens, para que o exame
    /// abra de qualquer modo. Devolve os nomes das séries abertas.
    @discardableResult
    static func openArrived(studyUID: String, context: IsiXPluginContext) throws -> [String] {
        let database = try context.database()
        let before = openSeriesUIDs(context)
        let protocolWorked = (try? apply(context: context, studyUID: studyUID, onlyRecognized: true)) != nil
        let now = openSeriesUIDs(context)
        let opened = now.subtracting(before)
        let series = try database.series(inStudy: studyUID)
        // Se o protocolo abriu alguma série, mesmo falhando depois em outra, o exame já está aberto.
        if protocolWorked || !opened.isEmpty {
            return series.filter { opened.contains($0.seriesInstanceUID) }.map { $0.seriesDescription ?? "" }
        }
        if series.contains(where: { now.contains($0.seriesInstanceUID) }) { return [] }
        let candidates = series
            .filter { $0.imageCount > 0 && !nonImageModalities.contains(($0.modality ?? "").uppercased()) }
            .sorted { ($0.seriesNumber ?? Int.max) < ($1.seriesNumber ?? Int.max) }
        guard let first = candidates.first else { return [] }
        try database.openViewer(forSeries: first.seriesInstanceUID)
        return [first.seriesDescription ?? ""]
    }

    /// Quantas séries sem posição no protocolo abrem de cada vez.
    static let extraSeriesAtOnce = 4

    /// Abre as séries de um exame, na ordem do protocolo da região dele. Chamado de novo com tudo aberto, passa à
    /// próxima região do exame e, depois, às séries que nenhum protocolo pediu.
    ///
    /// `onlyRecognized`: lança em vez de abrir séries de um exame que não é de neuro.
    static func apply(context: IsiXPluginContext, studyUID: String, onlyRecognized: Bool = false) throws -> MeasureOutcome {
        let database = try context.database()
        let series = try HeaderReader.series(inStudy: studyUID, database: database)
        let description = try database.study(withInstanceUID: studyUID)?.studyDescription
        let protocols = NeuroProtocols.protocolsFor(study: description, series: series)
        if protocols.isEmpty, onlyRecognized {
            throw PluginFailure("Não reconheci este exame como um dos de neuro.")
        }
        let alreadyOpen = openSeriesUIDs(context)
        for proto in protocols {
            let selection = NeuroProtocols.select(proto, from: series)
            let toOpen = selection.series.filter { !alreadyOpen.contains($0.uid) }
            guard !toOpen.isEmpty else { continue }
            for item in toOpen { try database.openViewer(forSeries: item.uid) }
            var text = "Séries abertas: " + toOpen.map(\.description).joined(separator: "; ") + "."
            if !selection.missing.isEmpty { text += " Não encontrei: " + selection.missing.joined(separator: ", ") + "." }
            PluginLog.note("protocolo \(proto.id): \(toOpen.count) série(s) aberta(s), \(selection.missing.count) posição(ões) sem série")
            return MeasureOutcome(title: proto.title, text: text)
        }
        // Nada do protocolo por abrir (ou exame de outra região): as séries que faltam ver.
        let rest = unopened(series, open: alreadyOpen)
        let title = protocols.first?.title ?? "Séries do exame"
        guard !rest.isEmpty else { return MeasureOutcome(title: title, text: "Todas as séries deste exame já estão abertas.") }
        let next = Array(rest.prefix(extraSeriesAtOnce))
        for item in next { try database.openViewer(forSeries: item.uid) }
        PluginLog.note("protocolo: \(next.count) série(s) fora do protocolo aberta(s), \(rest.count - next.count) por abrir")
        let more = rest.count > next.count ? " Repita o comando para as \(rest.count - next.count) restantes." : ""
        return MeasureOutcome(title: title, text: "Outras séries abertas: " + next.map(\.description).joined(separator: "; ") + "." + more)
    }

    /// As séries de imagem do exame que não estão abertas, na ordem dos números. Localizadores, telas de dose e
    /// capturas ficam de fora.
    static func unopened(_ series: [SeriesInfo], open: Set<String>) -> [SeriesInfo] {
        series
            .filter { $0.imageCount > 1 && ["MR", "CT"].contains($0.modality.uppercased()) && !open.contains($0.uid)
                && SeriesClassifier.classify($0) != .localizer }
            .sorted { ($0.seriesNumber ?? Int.max) < ($1.seriesNumber ?? Int.max) }
    }

    /// Abre, ao lado, a série equivalente do exame anterior do mesmo paciente.
    static func compareWithPrior(context: IsiXPluginContext, viewer: IsiXViewer?) throws -> MeasureOutcome {
        guard let viewer, viewer.isOpen else {
            throw PluginFailure("Abra a série que você quer comparar e repita o comando.")
        }
        let summary = try viewer.series()
        guard let studyUID = summary.studyInstanceUID, let seriesUID = summary.seriesInstanceUID else {
            throw PluginFailure("Esta janela não está ligada a um exame do banco de dados.")
        }
        let database = try context.database()
        guard let study = try database.study(withInstanceUID: studyUID) else {
            throw PluginFailure("Não encontrei este exame no banco de dados local.")
        }
        guard let patientID = study.patientID, !patientID.isEmpty else {
            throw PluginFailure("Este exame não tem identificação de paciente; não consigo procurar exames anteriores.")
        }
        let candidates = try database.studies(matching: IsiXStudyQuery(patientID: patientID)).map(StudyInfo.init)
        guard let prior = PriorStudies.previous(of: StudyInfo(study), among: candidates) else {
            throw PluginFailure("Não há exame anterior deste paciente, da mesma modalidade, no banco local. "
                + "Traga o exame anterior do PACS e repita o comando.")
        }
        let current = try database.series(withInstanceUID: seriesUID).map(SeriesInfo.init)
            ?? SeriesInfo(uid: seriesUID, description: summary.seriesDescription ?? "", modality: summary.modality ?? "",
                          imageCount: summary.sliceCount, seriesNumber: nil)
        let priorSeries = try database.series(inStudy: prior.uid).map(SeriesInfo.init)
        guard let match = PriorStudies.counterpart(of: current, in: priorSeries) else {
            throw PluginFailure("O exame anterior\(dateText(prior.date)) não tem série equivalente a «\(current.description)».")
        }
        if openSeriesUIDs(context).contains(match.uid) {
            return MeasureOutcome(title: "Comparar com exame anterior",
                                  text: "A série «\(match.description)» do exame anterior\(dateText(prior.date)) já está aberta.")
        }
        try database.openViewer(forSeries: match.uid)
        PluginLog.note("comparação: série equivalente do exame anterior aberta")
        return MeasureOutcome(title: "Comparar com exame anterior",
                              text: "Aberta a série «\(match.description)» do exame anterior\(dateText(prior.date)).")
    }

    private static func dateText(_ date: Date?) -> String {
        guard let date else { return "" }
        return " de " + Fmt.date(date)
    }
}
