//  NeuroLaudo — "Comparar com exame anterior": a série equivalente ao lado, no mesmo nível e rolando junto.

import Foundation
import IsiXPluginKit

@MainActor enum CompareCommand {
    struct Plan {
        var current: SeriesPlace
        var prior: SeriesPlace
        var priorStudy: StudyInfo
        var priorSeries: SeriesInfo
    }

    /// O que abrir para comparar com a série de `viewer`.
    static func plan(context: IsiXPluginContext, viewer: IsiXViewer?) throws -> Plan {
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
        guard study.patientID?.isEmpty == false else {
            throw PluginFailure("Este exame não tem identificação de paciente; não consigo procurar exames anteriores.")
        }
        guard let prior = try prior(of: study, database: database) else {
            throw PluginFailure("Não há exame anterior deste paciente, da mesma modalidade e região, no banco local. "
                + "Traga o exame anterior do PACS e repita o comando.")
        }
        return try plan(for: SeriesPlace(study: studyUID, series: seriesUID), inPrior: prior.uid, database: database)
    }

    /// O último exame do paciente da mesma modalidade e região, neste Mac.
    static func prior(of study: IsiXStudy, database: IsiXDatabase) throws -> StudyInfo? {
        guard let patientID = study.patientID, !patientID.isEmpty else { return nil }
        let candidates = try database.studies(matching: IsiXStudyQuery(patientID: patientID)).map(StudyInfo.init)
        return PriorStudies.previous(of: StudyInfo(study), among: candidates)
    }

    /// A série de `prior` equivalente à série `current`.
    static func plan(for current: SeriesPlace, inPrior prior: String, database: IsiXDatabase) throws -> Plan {
        var info = try database.series(withInstanceUID: current.series).map(SeriesInfo.init)
            ?? SeriesInfo(uid: current.series, description: "", modality: "", imageCount: 0, seriesNumber: nil)
        info.header = HeaderReader.header(ofSeries: current.series, database: database)
        let study = try studyInfo(prior, database)
        guard let match = PriorStudies.counterpart(of: info, in: try HeaderReader.series(inStudy: prior, database: database)) else {
            throw PluginFailure("O exame anterior\(dateText(study.date)) não tem série equivalente a «\(info.description)».")
        }
        return Plan(current: current, prior: SeriesPlace(study: prior, series: match.uid), priorStudy: study, priorSeries: match)
    }

    /// O par com a série do exame anterior que o usuário escolheu.
    static func plan(for current: SeriesPlace, with prior: SeriesPlace, database: IsiXDatabase) throws -> Plan {
        guard let series = try database.series(withInstanceUID: prior.series).map(SeriesInfo.init) else {
            throw PluginFailure("Não encontrei a série do exame anterior no banco de dados local.")
        }
        return Plan(current: current, prior: prior, priorStudy: try studyInfo(prior.study, database), priorSeries: series)
    }

    private static func studyInfo(_ uid: String, _ database: IsiXDatabase) throws -> StudyInfo {
        guard let study = try database.study(withInstanceUID: uid) else {
            throw PluginFailure("Não encontrei o exame anterior no banco de dados local.")
        }
        return StudyInfo(study)
    }

    /// As séries que existem nos dois exames, na ordem do atual: cada uma com a equivalente do anterior.
    static func plans(current: String, prior: String, database: IsiXDatabase) throws -> [Plan] {
        let old = try HeaderReader.series(inStudy: prior, database: database), study = try studyInfo(prior, database)
        return try HeaderReader.series(inStudy: current, database: database)
            .filter { $0.imageCount > 1 && SeriesClassifier.classify($0) != .localizer }
            .sorted { ($0.seriesNumber ?? .max, $0.uid) < ($1.seriesNumber ?? .max, $1.uid) }
            .compactMap { item in
                PriorStudies.counterpart(of: item, in: old).map {
                    Plan(current: SeriesPlace(study: current, series: item.uid), prior: SeriesPlace(study: prior, series: $0.uid),
                         priorStudy: study, priorSeries: $0)
                }
            }
    }

    static func dateText(_ date: Date?) -> String { date.map { " de " + Fmt.date($0) } ?? "" }

    /// `isFirst`: explica as teclas do par; ao passar de série em série, só o nome.
    static func outcome(_ plan: Plan, level: Level, isFirst: Bool) -> MeasureOutcome {
        var text = "«\(plan.priorSeries.description)»\(dateText(plan.priorStudy.date))"
        switch level {
        case .matched: text += ", no mesmo nível."
        case .approximate: text += ", em nível aproximado: confira."
        case .unavailable: text += ". Os planos não coincidem: role cada uma."
        }
        if isFirst { text += " ⌘→ passa para a próxima série dos dois exames; U volta a todas as janelas." }
        return MeasureOutcome(title: "Exame anterior ao lado", text: text, copyText: "")
    }

    // MARK: mesmo nível

    enum Level: Equatable { case matched, approximate, unavailable }

    /// Distância entre os cortes que entram na comparação, em mm: mais perto que isto só gasta tempo.
    static let sampleMM = 4.0

    /// A posição de cada corte ao longo da normal dos cortes de `reference`; `nil` se os planos são diferentes.
    private static func positions(of viewer: IsiXViewer, along reference: Vec3?) -> (values: [Double], normal: Vec3)? {
        guard let count = try? viewer.series().sliceCount, count > 1 else { return nil }
        var normal = reference
        var values: [Double] = []
        for slice in 0..<count {
            guard let g = try? viewer.geometry(slice: slice) else { return nil }
            if slice == 0 {
                let own = Vec3(g.rowDirection).cross(Vec3(g.columnDirection))
                if let reference, abs(own.dot(reference)) < 0.9 { return nil }
                normal = normal ?? own
            }
            guard let normal else { return nil }
            values.append(Vec3(g.imagePosition).dot(normal))
        }
        return normal.map { (values, $0) }
    }

    /// Os cortes que bastam para reconhecer o nível: um por posição, com pelo menos `sampleMM` entre eles.
    static func sample(_ positions: [Double]) -> [Int] {
        var chosen: [Int] = [], last = -Double.infinity
        for (index, position) in positions.enumerated().sorted(by: { ($0.element, $0.offset) < ($1.element, $1.offset) })
        where position - last >= sampleMM - 0.05 {
            chosen.append(index)
            last = position
        }
        return chosen
    }

    private static func stack(of viewer: IsiXViewer, positions: [Double], isCT: Bool) async -> LevelStack? {
        var sketches: [SliceSketch] = []
        for slice in sample(positions) {
            guard let image = try? viewer.image(slice: slice), let pixels = image.scalarPixels else { continue }
            sketches.append(LevelMatch.sketch(SliceImage(position: positions[slice], width: pixels.width, height: pixels.height,
                                                         columnSpacing: image.geometry.columnSpacing, rowSpacing: image.geometry.rowSpacing,
                                                         pixels: pixels.samples), isCT: isCT))
            // A tela continua respondendo enquanto os cortes são lidos.
            await Task.yield()
        }
        return LevelMatch.stack(sketches)
    }

    /// Leva `prior` ao nível em que `current` está.
    static func align(_ prior: IsiXViewer, to current: IsiXViewer) async -> Level {
        guard let here = positions(of: current, along: nil), let there = positions(of: prior, along: here.normal) else { return .unavailable }
        let isCT = (try? current.series().modality)?.uppercased() == "CT"
        guard let a = await stack(of: current, positions: here.values, isCT: isCT),
              let b = await stack(of: prior, positions: there.values, isCT: isCT),
              let slice = try? current.currentPosition().slice, here.values.indices.contains(slice) else { return .unavailable }
        let position = here.values[slice]
        let level: Level, target: Double
        if let found = LevelMatch.offset(from: a, to: b) {
            (level, target) = (.matched, position + found.offsetMM)
            PluginLog.note("comparação: mesmo nível a \(Int(found.offsetMM.rounded())) mm, semelhança \(Fmt.number(found.score, decimals: 2))")
        } else if let fraction = LevelMatch.proportional(position, from: a, to: b) {
            (level, target) = (.approximate, fraction)
            PluginLog.note("comparação: nível pela altura relativa")
        } else {
            return .unavailable
        }
        guard let best = nearest(to: target, in: there.values, like: slice, of: here.values),
              (try? prior.setCurrentSlice(best)) != nil else { return .unavailable }
        return level
    }

    /// O corte mais perto de `target`. Se a posição se repete (difusão com vários valores de b), a mesma repetição do atual.
    static func nearest(to target: Double, in positions: [Double], like slice: Int, of current: [Double]) -> Int? {
        guard let distance = positions.map({ abs($0 - target) }).min() else { return nil }
        let same = positions.indices.filter { abs(abs(positions[$0] - target) - distance) < 0.05 }
        guard let first = same.first else { return nil }
        let twins = same.filter { abs(positions[$0] - positions[first]) < 0.05 }
        let turn = current.indices.filter { $0 < slice && abs(current[$0] - current[slice]) < 0.05 }.count
        return twins[min(turn, twins.count - 1)]
    }
}
