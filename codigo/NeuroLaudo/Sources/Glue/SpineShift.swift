//  NeuroLaudo — onde um exame da coluna está no outro, do mesmo paciente: lê, direto dos arquivos, os cortes do meio dos sagitais dos
//  dois e os sobrepõe. As séries não precisam estar abertas.

import Foundation
import IsiXPluginKit

@MainActor enum SpineShift {
    enum Answer: Equatable, Sendable {
        /// O exame não é de coluna: o conteúdo dos cortes basta para achar o nível.
        case notSpine
        /// É de coluna, mas os dois exames não têm sagitais do mesmo tipo.
        case unknown
        case found(Found)
    }

    struct Found: Equatable, Sendable {
        /// Quanto somar à posição de um ponto de um exame para achar o mesmo ponto no outro, em mm.
        var shift: Vec3
        var trust: Trust
    }

    enum Trust: Sendable {
        /// Os sagitais coincidem em uma posição só.
        case certain
        /// A posição mais provável; a vértebra pode ser a vizinha.
        case likely
        /// As imagens não puderam ser lidas: só o centro dos dois campos.
        case centers
    }

    /// O que falta ler e calcular.
    private struct Job: Sendable {
        var key: String
        var own: [URL]
        var others: [[URL]]
        var isCT: Bool
    }

    private static var known: [String: Found] = [:]

    /// Onde está, no exame `other`, o que a série `series` de `study` mostra na altura `height`. Prende a tela por uma fração de segundo.
    static func find(_ series: SeriesInfo, at height: Double?, of study: StudyInfo, among own: [SeriesInfo], in other: [SeriesInfo],
                     database: IsiXDatabase) -> Answer {
        switch question(series, at: height, of: study, among: own, in: other, database: database) {
        case .answered(let answer): return answer
        case .open(let job): return remember(compute(job), job)
        }
    }

    /// O mesmo, sem prender a tela.
    static func search(_ series: SeriesInfo, at height: Double?, of study: StudyInfo, among own: [SeriesInfo], in other: [SeriesInfo],
                       database: IsiXDatabase) async -> Answer {
        switch question(series, at: height, of: study, among: own, in: other, database: database) {
        case .answered(let answer): return answer
        case .open(let job):
            let result = await Task.detached(priority: .userInitiated) { compute(job) }.value
            return remember(result, job)
        }
    }

    private enum Question {
        case answered(Answer)
        case open(Job)
    }

    private static func question(_ series: SeriesInfo, at height: Double?, of study: StudyInfo, among own: [SeriesInfo], in other: [SeriesInfo],
                                 database: IsiXDatabase) -> Question {
        let regions = StudyRegion.regions(study: study.description, series: own)
        guard regions.contains(.spine) else { return .answered(.notSpine) }
        // Crânio e coluna no mesmo exame: a cabeça não acompanha o pescoço, e no encéfalo o conteúdo dos axiais basta.
        let isBrainOnly = [.flair, .dwi, .adc, .swi, .perfusion].contains(SeriesClassifier.classify(series))
        if regions.count > 1, let part = StudyRegion.said(by: series) ?? (isBrainOnly ? .brain : nil), part != .spine { return .answered(.notSpine) }
        guard let pick = SagittalMatch.sagittals(for: series, at: height, in: own, and: other) else { return .answered(.unknown) }
        // Um exame que ainda está chegando ganha cortes: a resposta vale para estes números de imagens.
        let key = ([pick.own] + pick.other).map { "\($0.uid) \($0.imageCount)" }.joined(separator: "|")
        if let found = known[key] { return .answered(.found(found)) }
        return .open(Job(key: key, own: middle(of: pick.own, isPrior: false, database), others: pick.other.map { middle(of: $0, isPrior: true, database) },
                         isCT: series.modality.uppercased() == "CT"))
    }

    private static func remember(_ result: (found: Found?, note: String), _ job: Job) -> Answer {
        PluginLog.note("coluna: \(result.note)")
        guard let found = result.found else { return .unknown }
        if known.count > 500 { known.removeAll() }
        known[job.key] = found
        return .found(found)
    }

    /// Os arquivos dos cortes do meio, na ordem em que estão lado a lado, sem os que estão perto demais um do outro.
    private static func middle(of series: SeriesInfo, isPrior: Bool, _ database: IsiXDatabase) -> [URL] {
        let images = ((try? database.images(inSeries: SeriesParts.id(of: series.uid, database: database))) ?? []).sorted {
            ($0.sliceLocation ?? 0, $0.instanceNumber ?? 0, $0.sopInstanceUID) < ($1.sliceLocation ?? 0, $1.instanceNumber ?? 0, $1.sopInstanceUID)
        }
        var last = -Double.infinity
        let apart = images.filter { image in
            guard let place = image.sliceLocation else { return true }
            guard place - last >= SagittalMatch.stepMM else { return false }
            last = place
            return true
        }
        // Sem a posição de cada um, todos parecem estar no mesmo lugar: vale a ordem deles.
        let chosen = apart.count < 3 ? images : apart
        return chosen[SagittalMatch.needed(of: chosen.count, isPrior: isPrior)].compactMap(\.file)
    }

    /// Lê os arquivos e sobrepõe os sagitais.
    nonisolated private static func compute(_ job: Job) -> (found: Found?, note: String) {
        func bytes(_ file: URL) -> [UInt8] { (try? Data(contentsOf: file)).map { [UInt8]($0) } ?? [] }
        func slices(_ files: [URL]) -> [PlacedSlice] { files.compactMap { PlacedSlice(file: bytes($0), jpeg2000: SystemImages.jpeg2000) } }
        let own = slices(job.own)
        var best: SagittalMatch.Found?
        // Achada uma posição certa, as outras séries só gastariam tempo.
        for files in job.others where !own.isEmpty && best?.isCertain != true {
            guard let match = SagittalMatch.find(own, in: slices(files), isCT: job.isCT) else { continue }
            guard let last = best else { best = match; continue }
            if match.isCertain != last.isCertain ? match.isCertain : match.score > last.score { best = match }
        }
        if let best {
            return (Found(shift: best.shift, trust: best.isCertain ? .certain : .likely),
                    "\(best.isCertain ? "mesmo nível" : "nível provável") pelos sagitais a \(Int(best.shift.z.rounded())) mm, semelhança "
                        + "\(Fmt.number(best.score, decimals: 2)), folga \(Fmt.number(best.margin, decimals: 2))")
        }
        // O cabeçalho nunca é comprimido.
        let first = job.own.isEmpty ? [] : bytes(job.own[job.own.count / 2]), files = job.others.first ?? []
        let format = DicomReader(file: first)?.syntax ?? "desconhecido"
        guard let here = DicomHeader(bytes: first)?.center, !files.isEmpty, let there = DicomHeader(bytes: bytes(files[files.count / 2]))?.center else {
            return (nil, "sagitais sem leitura, formato \(format)")
        }
        return (Found(shift: there - here, trust: .centers), "sagitais sem leitura, formato \(format): nível pelo centro deles, a \(Int((there - here).z.rounded())) mm")
    }
}
