//  NeuroLaudo — "Comparar com exame anterior": a série equivalente ao lado, no mesmo nível e rolando junto.

import Foundation
import IsiXPluginKit

@MainActor enum CompareCommand {
    struct Plan {
        var current: SeriesPlace
        var prior: SeriesPlace
        var priorStudy: StudyInfo
        var priorSeries: SeriesInfo
        var currentSeries: SeriesInfo?
        /// Falso enquanto a série equivalente do anterior ainda não chegou do PACS.
        var isMatched = true
        /// A série que se lia, se o exame anterior não tem equivalente a ela.
        var lacking: String?
        /// A série do exame atual que entrou no lugar dela.
        var instead: String?
        /// A do anterior entrou pelos cortes finos, para o MPR dele.
        var isVolume = false
        /// A do anterior tem cortes grossos e fica ao lado do MPR do atual, que se inclina como ela.
        var isSlices = false
        /// Nesse caso, a que entraria sem o MPR, se é outra: volta se ele não abrir. No máximo uma.
        var usual: [Plan] = []

        private var onlyPriorHasContrast: Bool? {
            currentSeries.flatMap { VolumeChoice.hasOnlyPriorContrast(SeriesClassifier.classify($0), SeriesClassifier.classify(priorSeries)) }
        }
        /// Um T1 com contraste ao lado de um sem contraste.
        var isMixedT1: Bool { onlyPriorHasContrast != nil && [.t1, .t1Contrast].contains(SeriesClassifier.classify(priorSeries)) }
        /// Um realce só de um dos lados não pode parecer novo, nem ter sumido.
        var contrastText: String { onlyPriorHasContrast.map { $0 ? " (com contraste)" : " (ao que consta, sem contraste)" } ?? "" }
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
    /// `isArriving`: o antigo ainda está chegando; sem a equivalente à que se lia, ele fica como está até ela chegar. `height`: a
    /// altura do corte à mostra.
    static func plan(prior: SeriesPlace, at height: Double? = nil, inCurrent current: String, reading: SeriesPlace?, isAsked: Bool, isArriving: Bool,
                     database: IsiXDatabase) throws -> Plan {
        let old = try HeaderReader.series(inStudy: prior.study, database: database)
        let new = try HeaderReader.series(inStudy: current, database: database), study = try studyInfo(prior.study, database)
        /// A série `uid` de um exame e a equivalente no outro. O localizador não serve para comparar.
        func match(_ uid: String?, at height: Double?, of own: [SeriesInfo], in other: [SeriesInfo]) -> (own: SeriesInfo, other: SeriesInfo)? {
            guard let item = own.first(where: { $0.uid == uid }), SeriesClassifier.classify(item) != .localizer else { return nil }
            return counterpart(of: item, at: height, among: own, in: other, study: study, database: database).map { (item, $0) }
        }
        func plan(_ now: SeriesInfo, _ before: SeriesInfo) -> Plan {
            Plan(current: SeriesPlace(study: current, series: now.uid), prior: SeriesPlace(study: prior.study, series: before.uid),
                 priorStudy: study, priorSeries: before, currentSeries: now)
        }
        let chosen = match(prior.series, at: height, of: old, in: new).map { plan($0.other, $0.own) }
        let read = match(reading?.series, at: nil, of: new, in: old).map { plan($0.own, $0.other) }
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

    /// A série de `prior` equivalente à série `current`. `height`: a altura do corte à mostra.
    /// `others`: sem equivalente, vale a série mais parecida ou, sem ela, a primeira destas que os dois exames têm; `nil`: só a equivalente.
    static func plan(for current: SeriesPlace, at height: Double? = nil, inPrior prior: String, orElse others: [SeriesPlace]? = nil,
                     database: IsiXDatabase) throws -> Plan {
        let info = try HeaderReader.info(ofSeries: current.series, database: database)
            ?? SeriesInfo(uid: current.series, description: "", modality: "", imageCount: 0, seriesNumber: nil)
        let study = try studyInfo(prior, database)
        let own = try HeaderReader.series(inStudy: current.study, database: database), old = try HeaderReader.series(inStudy: prior, database: database)
        func pair(_ place: SeriesPlace, _ item: SeriesInfo, at height: Double?, isClosest: Bool = false) -> Plan? {
            counterpart(of: item, at: height, among: own, in: old, study: study, isClosest: isClosest, database: database).map {
                Plan(current: place, prior: SeriesPlace(study: prior, series: $0.uid), priorStudy: study, priorSeries: $0, currentSeries: item)
            }
        }
        if let same = pair(current, info, at: height) { return same }
        if let others {
            var found = pair(current, info, at: height, isClosest: true)
            for place in others where found == nil && place != current {
                guard let item = own.first(where: { $0.uid == place.series }) else { continue }
                found = pair(place, item, at: nil)
                found?.instead = item.description
            }
            found?.lacking = info.description
            if let found { return found }
        }
        throw PluginFailure("O exame anterior\(dateText(study.date)) não tem série equivalente a «\(info.description)».")
    }

    /// Com o MPR de `current` na frente, o que se compara é outro MPR: serve a série do anterior que tem cortes finos, mesmo de outro plano, com
    /// ou sem contraste. `usual`: o par de sempre. `nil`: ele já serve, ou o anterior não tem outra.
    static func volume(for current: SeriesPlace, inPrior prior: String, insteadOf usual: Plan?, database: IsiXDatabase) throws -> Plan? {
        let isSame = usual?.current == current
        if isSame, let series = usual?.priorSeries, VolumeChoice.isThin(series) { return nil }
        guard let info = try HeaderReader.info(ofSeries: current.series, database: database),
              let best = VolumeChoice.twin(of: info, in: try HeaderReader.series(inStudy: prior, database: database)) else { return nil }
        return Plan(current: current, prior: SeriesPlace(study: prior, series: best.uid), priorStudy: try studyInfo(prior, database), priorSeries: best,
                    currentSeries: info, lacking: SeriesClassifier.classify(best) == SeriesClassifier.classify(info) ? nil : info.description, isVolume: true,
                    usual: isSame ? [usual].compactMap { $0 } : [])
    }

    /// Com o MPR de `current` na frente, e sem cortes finos no anterior: a série de cortes grossos dele que fica ao lado do MPR. `plane`: o que se
    /// quer ver. `isShown`: a de `usual` já está na tela, e só sai se outra é mais parecida com a de hoje.
    static func slices(for current: SeriesPlace, inPrior prior: String, insteadOf usual: Plan?, like plane: ImagePlane, isShown: Bool = false,
                       database: IsiXDatabase) throws -> Plan? {
        let same = usual?.current == current ? usual : nil
        if let same, VolumeChoice.isThin(same.priorSeries) { return nil }
        guard let info = try HeaderReader.info(ofSeries: current.series, database: database),
              var best = VolumeChoice.slices(of: info, in: try HeaderReader.series(inStudy: prior, database: database), like: plane) else { return nil }
        let kind = SeriesClassifier.classify(best)
        if isShown, let same, SeriesClassifier.classify(same.priorSeries) == kind { best = same.priorSeries }
        return Plan(current: current, prior: SeriesPlace(study: prior, series: best.uid), priorStudy: try studyInfo(prior, database), priorSeries: best,
                    currentSeries: info, lacking: kind == SeriesClassifier.classify(info) ? nil : info.description, isSlices: true,
                    usual: same.map { $0.priorSeries.uid == best.uid ? [] : [$0] } ?? [])
    }

    /// O par com a série do exame anterior que o usuário escolheu.
    static func plan(for current: SeriesPlace, with prior: SeriesPlace, database: IsiXDatabase) throws -> Plan {
        guard let series = try HeaderReader.info(ofSeries: prior.series, database: database) else {
            throw PluginFailure("Não encontrei a série do exame anterior no banco de dados local.")
        }
        return Plan(current: current, prior: prior, priorStudy: try studyInfo(prior.study, database), priorSeries: series,
                    currentSeries: try? HeaderReader.info(ofSeries: current.series, database: database))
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
        let new = try HeaderReader.series(inStudy: current, database: database)
        return new.filter { $0.imageCount > 1 && SeriesClassifier.classify($0) != .localizer }
            .sorted { ($0.seriesNumber ?? .max, $0.uid) < ($1.seriesNumber ?? .max, $1.uid) }
            .compactMap { item in
                counterpart(of: item, at: nil, among: new, in: old, study: study, database: database).map {
                    Plan(current: SeriesPlace(study: current, series: item.uid), prior: SeriesPlace(study: prior, series: $0.uid),
                         priorStudy: study, priorSeries: $0, currentSeries: item)
                }
            }
    }

    /// A série de `other` equivalente a `item`, do exame com as séries `own`. Uma coluna pode ter o mesmo axial em blocos, com qualquer nome:
    /// vem o que cobre a altura `height` ou, sem ela, o trecho de `item`.
    private static func counterpart(of item: SeriesInfo, at height: Double?, among own: [SeriesInfo], in other: [SeriesInfo], study: StudyInfo,
                                    isClosest: Bool = false, database: IsiXDatabase) -> SeriesInfo? {
        let all = PriorStudies.candidates(for: item, in: other, isClosest: isClosest)
        guard all.filter({ $0.plane == item.plane }).count > 1,
              case .found(let found) = SpineShift.find(item, at: height ?? item.header?.heights?.center, of: study, among: own, in: other, database: database) else {
            return PriorStudies.counterpart(of: item, in: other, isClosest: isClosest)
        }
        // No sagital, a altura do corte não diz nada: vale o campo inteiro.
        let shown = item.plane == .axial ? height.map { $0...$0 } : nil
        let stretch = (shown ?? HeaderReader.measured([item], database: database).first?.coverage)
            .map { $0.lowerBound + found.shift.z...$0.upperBound + found.shift.z }
        return PriorStudies.counterpart(of: item, in: HeaderReader.measured(all, database: database), covering: stretch, isClosest: isClosest)
    }

    static func dateText(_ date: Date?) -> String { date.map { " de " + Fmt.date($0) } ?? "" }

    /// `isFirst`: explica as teclas do par; ao passar de série em série, só o nome.
    /// `note`: o que dizer no lugar de como seguir.
    static func outcome(_ plan: Plan, level: Level, isFirst: Bool, note: String? = nil) -> MeasureOutcome {
        var text = "«\(plan.priorSeries.description)»\(plan.contrastText)\(dateText(plan.priorStudy.date))"
        if let lacks = lackingText(plan) { text = lacks + "Comparando " + (plan.instead.map { "«\($0)» " } ?? "") + "com " + text }
        switch level {
        case .matched: text += ", no mesmo nível."
        case .tilted(let degrees):
            text += ", no mesmo nível no meio da imagem. Os cortes têm inclinações diferentes (cerca de \(degrees)°)."
        case .approximate: text += ", em nível aproximado: confira."
        case .outside: text += ". Ele não tem corte neste nível: este é o mais próximo."
        case .unavailable: text += ". Os planos não coincidem: role cada uma."
        }
        if let note { text += " " + note } else if isFirst { text += " ⌘→ passa para a próxima série dos dois exames; U volta a todas as janelas." }
        return MeasureOutcome(title: "Exame anterior na tela", text: text, copyText: "")
    }

    private static func lackingText(_ plan: Plan) -> String? {
        plan.lacking.map { "O exame anterior não tem equivalente a «\($0)»" + (plan.isVolume ? " em cortes finos. " : ". ") }
    }

    /// O que dizer com os MPR dos dois exames lado a lado.
    static func planesOutcome(_ plan: Plan) -> MeasureOutcome {
        MeasureOutcome(title: "MPR dos dois exames", text: (lackingText(plan) ?? "")
            + "«\(plan.priorSeries.description)»\(plan.contrastText)\(dateText(plan.priorStudy.date)) ao lado, no mesmo ponto e na mesma "
            + "inclinação. Mexa em um e o outro acompanha. Y volta às séries, e U, ao MPR de antes.", copyText: "")
    }

    /// O que dizer com o MPR do exame atual ao lado de uma série do anterior. `isFirst` falso: só passou a outra série dele.
    static func slicesOutcome(_ plan: Plan, isInside: Bool, isFirst: Bool) -> MeasureOutcome {
        let thickness = plan.priorSeries.header?.sliceThicknessMM.map { ", em cortes de \(Fmt.number($0, decimals: $0 == $0.rounded() ? 0 : 1)) mm" } ?? ""
        var text = (isFirst ? lackingText(plan) ?? "" : "")
            + "«\(plan.priorSeries.description)»\(plan.contrastText)\(dateText(plan.priorStudy.date))\(thickness), ao lado do MPR, "
            + (isInside ? "no corte da cruz." : "que ela não alcança: este é o corte mais próximo da cruz.")
        if isFirst {
            text += " O MPR ficou no plano dela, na mesma inclinação e do mesmo tamanho; dois cliques nele mostram os três planos. Mexa em um e o outro "
                + "acompanha; ⌘→ mostra outra série dele no mesmo ponto. Y volta às séries, e U, ao MPR de antes."
        }
        return MeasureOutcome(title: "MPR e o exame anterior", text: text, copyText: "")
    }

    // MARK: mesmo nível

    enum Level: Equatable {
        case matched, approximate
        /// O mesmo nível só no meio da imagem: a cabeça mais ou menos fletida, ou o gantry inclinado, em um dos exames.
        case tilted(degrees: Int)
        /// O outro exame não chega a esta altura.
        case outside
        case unavailable
    }

    /// Distância entre os cortes que entram na comparação, em mm: mais perto que isto só gasta tempo.
    static let sampleMM = 4.0

    /// Os cortes que bastam para reconhecer o nível: um por posição, com pelo menos `sampleMM` entre eles.
    static func sample(_ positions: [Double]) -> [Int] {
        var chosen: [Int] = [], last = -Double.infinity
        for (index, position) in positions.enumerated().sorted(by: { ($0.element, $0.offset) < ($1.element, $1.offset) })
        where position.isFinite && position - last >= sampleMM - 0.05 {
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
                                                         top: Vec3(image.geometry.imagePosition).dot(Vec3(image.geometry.columnDirection)),
                                                         pixels: pixels.samples), isCT: isCT))
            // A tela continua respondendo enquanto os cortes são lidos.
            await Task.yield()
        }
        return LevelMatch.stack(sketches)
    }

    /// A partir desta inclinação entre os cortes, em graus, o aviso a diz: a 8 cm do meio, 10 graus são 14 mm.
    private static let tellTilt = 10.0

    /// Mais longe que isto, em mm, o corte mais próximo é de outro nível.
    private static let sameLevelMM = 12.0

    /// Leva `prior` ao nível em que `current` está. `spine`: onde, pelos sagitais, uma coluna está na outra. `twins`: os pares de cortes,
    /// quando os dois exames são feitos em blocos, um por disco, ou quando o anterior só cobre uma parte do atual.
    static func align(_ prior: IsiXViewer, to current: IsiXViewer, spine: SpineShift.Answer = .notSpine) async -> (level: Level, twins: BlockTwins?) {
        guard let own = SlicePlanes(of: current), let other = SlicePlanes(of: prior), let direction = own.direction, let across = other.direction,
              abs(direction.dot(across)) >= (spine == .notSpine ? 0.85 : 0.9) else { return (.unavailable, nil) }
        let here = own.levels(along: direction), there = other.levels(along: direction)
        // A imagem de referência da GE, em que a série abre, não é um corte: a trava do IsiX guardaria uma distância sem sentido.
        if let slice = try? current.currentPosition().slice, here.indices.contains(slice), !here[slice].isFinite {
            let middle = own.centers[slice].dot(direction)
            if let cut = here.indices.min(by: { abs(here[$0] - middle) < abs(here[$1] - middle) }) { try? current.setCurrentSlice(cut) }
        }
        let isCT = (try? current.series().modality)?.uppercased() == "CT"
        /// A mesma imagem nos dois exames, pelo conteúdo dos cortes. `near`: só até `sameLevelMM` desta diferença.
        func content(near: Double? = nil, isSameTarget: Bool = false) async -> (offset: Double, level: Level)? {
            guard let a = await stack(of: current, positions: here, isCT: isCT), let b = await stack(of: prior, positions: there, isCT: isCT),
                  let slice = try? current.currentPosition().slice, here.indices.contains(slice) else { return nil }
            if let found = LevelMatch.offset(from: a, to: b, near: near.map { $0 - sameLevelMM...$0 + sameLevelMM }, isSameTarget: isSameTarget) {
                let level = found.isCertain ? "mesmo nível" : "nível provável", offset = found.offset(at: here[slice])
                PluginLog.note("comparação: \(level) a \(Int(offset.rounded())) mm, semelhança \(Fmt.number(found.score, decimals: 2)), "
                               + "inclinação \(Int(found.tilt.rounded())) graus")
                guard found.isCertain else { return (offset, .approximate) }
                return (offset, abs(found.tilt) < tellTilt ? .matched : .tilted(degrees: Int((abs(found.tilt) / 5).rounded()) * 5))
            }
            guard near == nil, let fraction = LevelMatch.proportional(here[slice], from: a, to: b) else { return nil }
            PluginLog.note("comparação: nível pela altura relativa")
            return (fraction - here[slice], .approximate)
        }
        let found: (offset: Double, level: Level)?
        switch spine {
        case .notSpine: found = await content(isSameTarget: true)
        // Vértebras vizinhas se parecem: sem o sagital, o axial pode acertar a do lado.
        case .unknown: found = await content().map { ($0.offset, .approximate) }
        case .found(let spine):
            let offset = spine.shift.dot(direction)
            if spine.trust == .centers, abs(direction.z) > 0.7, let near = await content(near: offset) {
                found = (near.offset, .approximate)
            } else {
                found = (offset, spine.trust == .certain ? .matched : .approximate)
            }
        }
        guard let (offset, level) = found, let slice = try? current.currentPosition().slice, here.indices.contains(slice) else { return (.unavailable, nil) }
        let target = here[slice] + offset
        var twins: BlockTwins?
        if case .found(let spine) = spine, spine.trust == .certain { twins = own.pairs(with: other, shift: spine.shift) }
        if twins == nil {
            let blocks = own.twins(in: other, direction: direction, offset: offset)
            if !blocks.isEmpty { twins = BlockTwins(prior: blocks, current: other.twins(in: own, direction: direction, offset: -offset)) }
        }
        guard let best = twins?.prior[slice] ?? nearest(to: target, in: there, like: slice, of: here),
              (try? prior.setCurrentSlice(best)) != nil else { return (.unavailable, nil) }
        PluginLog.note("comparação: corte \(best + 1) de \(there.count)")
        let isOutside = twins?.prior[slice] == nil && abs(there[best] - target) > sameLevelMM
        if twins == nil, isOutside {
            // A trava do IsiX guardaria a distância errada: cada corte passa a ter o seu par, e os que sobram ficam com o da ponta.
            func pairs(_ from: [Double], _ to: [Double], _ offset: Double) -> [Int: Int] {
                Dictionary(uniqueKeysWithValues: from.indices.compactMap { index in nearest(to: from[index] + offset, in: to, like: index, of: from).map { (index, $0) } })
            }
            return (.outside, BlockTwins(prior: pairs(here, there, offset), current: pairs(there, here, -offset)))
        }
        return (isOutside ? .outside : level, twins)
    }

    /// Onde a série `current`, na altura `height`, está no exame anterior, se for coluna.
    static func spine(_ current: SeriesPlace, at height: Double?, inPrior prior: String, database: IsiXDatabase) async -> SpineShift.Answer {
        guard let new = try? HeaderReader.series(inStudy: current.study, database: database), let item = new.first(where: { $0.uid == current.series }),
              let old = try? HeaderReader.series(inStudy: prior, database: database), let study = try? studyInfo(prior, database) else { return .notSpine }
        return await SpineShift.search(item, at: height, of: study, among: new, in: old, database: database)
    }

    /// A altura no paciente do corte à mostra em uma janela.
    static func height(shownIn viewer: IsiXViewer) -> Double? {
        (try? viewer.currentPosition().slice).flatMap { PlaceKeeper.Spot(viewer, $0) }?.center.z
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
