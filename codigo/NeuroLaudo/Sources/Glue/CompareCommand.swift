//  NeuroLaudo — "Comparar com exame anterior": a série equivalente ao lado, no mesmo nível e rolando junto.

import Foundation
import IsiXPluginKit

@MainActor enum CompareCommand {
    struct Plan {
        var current: SeriesPlace
        var prior: SeriesPlace
        var priorStudy: StudyInfo
        var priorSeries: SeriesInfo
        /// Falso enquanto a série equivalente do anterior ainda não chegou do PACS.
        var isMatched = true
    }

    /// Os dois exames a pôr lado a lado, com `front` na frente; `nil` se o paciente não tem outro comparável neste Mac.
    /// `reading`: exames que estão na tela ou que saíram dela para `front` entrar.
    static func sides(front: String, reading: Set<String>, database: IsiXDatabase) throws -> (current: StudyInfo, prior: StudyInfo)? {
        guard let study = try database.study(withInstanceUID: front) else {
            throw PluginFailure("Não encontrei este exame no banco de dados local.")
        }
        guard study.patientID?.isEmpty == false else {
            throw PluginFailure("Este exame não tem identificação de paciente; não consigo procurar exames anteriores.")
        }
        return PriorStudies.sides(front: info(study, database: database), among: try studies(ofPatient: study, database: database), reading: reading)
    }

    /// Um exame para comparar com outros. Se o nome dele só lista opções, vale o que as séries dizem que foi feito.
    static func info(_ study: IsiXStudy, database: IsiXDatabase) -> StudyInfo {
        var info = StudyInfo(study)
        if StudyRegion.offersOptions(info.description ?? "") {
            info.description = StudyRegion.precise(info.description, series: (try? HeaderReader.series(inStudy: info.uid, database: database)) ?? [])
        }
        return info
    }

    /// Os exames neste Mac do paciente deste exame, inclusive ele.
    static func studies(ofPatient study: IsiXStudy, database: IsiXDatabase) throws -> [StudyInfo] {
        try exams(ofPatient: study, database: database).map { info($0, database: database) }
    }

    private static func exams(ofPatient study: IsiXStudy, database: IsiXDatabase) throws -> [IsiXStudy] {
        guard let id = study.patientID, !id.isEmpty else { return [] }
        let patient = PatientIdentity(study)
        return try database.studies(matching: IsiXStudyQuery(patientID: id)).filter { PatientIdentity($0).isSame(as: patient) }
    }

    /// Este é o exame antigo de um paciente que tem outro bem mais novo neste Mac? Só olha as datas, sem ler as séries.
    static func isOld(_ study: IsiXStudy, database: IsiXDatabase) -> Bool {
        PriorStudies.isOld(StudyInfo(study), among: ((try? exams(ofPatient: study, database: database)) ?? []).map { StudyInfo($0) })
    }

    /// A janela da frente é do exame antigo (`prior`): a série do atual é a equivalente à dela, a que se lia (`reading`) ou,
    /// sem nenhuma das duas, a primeira que os dois exames têm. `isAsked` falso: ninguém escolheu a série de `prior`.
    /// `isArriving`: o antigo ainda está chegando; sem a equivalente à que se lia, ele fica como está até ela chegar.
    static func plan(prior: SeriesPlace, inCurrent current: String, reading: SeriesPlace?, isAsked: Bool, isArriving: Bool,
                     database: IsiXDatabase) throws -> Plan {
        let old = try HeaderReader.series(inStudy: prior.study, database: database)
        let new = try HeaderReader.series(inStudy: current, database: database), study = try studyInfo(prior.study, database)
        /// A série `uid` de um exame e a equivalente no outro. O localizador não serve para comparar.
        func match(_ uid: String?, of own: [SeriesInfo], in other: [SeriesInfo]) -> (own: SeriesInfo, other: SeriesInfo)? {
            guard let item = own.first(where: { $0.uid == uid }), SeriesClassifier.classify(item) != .localizer else { return nil }
            return PriorStudies.counterpart(of: item, in: other).map { (item, $0) }
        }
        func plan(_ now: SeriesInfo, _ before: SeriesInfo) -> Plan {
            Plan(current: SeriesPlace(study: current, series: now.uid), prior: SeriesPlace(study: prior.study, series: before.uid),
                 priorStudy: study, priorSeries: before)
        }
        let chosen = match(prior.series, of: old, in: new).map { plan($0.other, $0.own) }
        let read = match(reading?.series, of: new, in: old).map { plan($0.own, $0.other) }
        if isArriving, !isAsked, read == nil, let shown = old.first(where: { $0.uid == prior.series }),
           let mine = new.first(where: { $0.uid == reading?.series }) ?? new.filter({ $0.imageCount > 1 && SeriesClassifier.classify($0) != .localizer })
            .min(by: { ($0.seriesNumber ?? .max, $0.uid) < ($1.seriesNumber ?? .max, $1.uid) }) {
            var waiting = plan(mine, shown)
            waiting.isMatched = false
            return waiting
        }
        if let best = isAsked ? chosen ?? read : read ?? chosen { return best }
        guard let first = try plans(current: current, prior: prior.study, database: database).first else {
            throw PluginFailure("Este exame\(dateText(study.date)) e o mais novo não têm uma série em comum para comparar.")
        }
        return first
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
        return info(study, database: database)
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

    /// Onde estão os cortes de uma série.
    private static func planes(of viewer: IsiXViewer) -> SlicePlanes? {
        guard let count = try? viewer.series().sliceCount, count > 1 else { return nil }
        var planes = SlicePlanes(centers: [], normals: [])
        for slice in 0..<count {
            guard let g = try? viewer.geometry(slice: slice) else { return nil }
            planes.centers.append(Vec3(g.patientPoint(of: IsiXPixelPoint(x: Double(g.columns) / 2, y: Double(g.rows) / 2))))
            planes.normals.append(Vec3(g.rowDirection).cross(Vec3(g.columnDirection)))
        }
        return planes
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

    /// Leva `prior` ao nível em que `current` está. `twins`: os pares de cortes, quando os dois exames são feitos em blocos, um por disco.
    static func align(_ prior: IsiXViewer, to current: IsiXViewer) async -> (level: Level, twins: BlockTwins?) {
        guard let own = planes(of: current), let other = planes(of: prior), let direction = own.direction, let across = other.direction,
              abs(direction.dot(across)) >= 0.9 else { return (.unavailable, nil) }
        let here = own.positions(along: direction), there = other.positions(along: direction)
        let isCT = (try? current.series().modality)?.uppercased() == "CT"
        guard let a = await stack(of: current, positions: here, isCT: isCT), let b = await stack(of: prior, positions: there, isCT: isCT),
              let slice = try? current.currentPosition().slice, here.indices.contains(slice) else { return (.unavailable, nil) }
        let position = here[slice]
        let level: Level, target: Double
        if let found = LevelMatch.offset(from: a, to: b) {
            (level, target) = (.matched, position + found.offsetMM)
            PluginLog.note("comparação: mesmo nível a \(Int(found.offsetMM.rounded())) mm, semelhança \(Fmt.number(found.score, decimals: 2))")
        } else if let fraction = LevelMatch.proportional(position, from: a, to: b) {
            (level, target) = (.approximate, fraction)
            PluginLog.note("comparação: nível pela altura relativa")
        } else {
            return (.unavailable, nil)
        }
        let offset = target - position, twins = own.twins(in: other, direction: direction, offset: offset)
        guard let best = twins[slice] ?? nearest(to: target, in: there, like: slice, of: here),
              (try? prior.setCurrentSlice(best)) != nil else { return (.unavailable, nil) }
        return (level, twins.isEmpty ? nil : BlockTwins(prior: twins, current: other.twins(in: own, direction: direction, offset: -offset)))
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
