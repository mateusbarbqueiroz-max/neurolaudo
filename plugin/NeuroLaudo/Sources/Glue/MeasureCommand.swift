//  NeuroLaudo — "Medir": uma tecla para todas as medidas. Reconhece a medida pelas linhas desenhadas.

import Foundation
import IsiXPluginKit

@MainActor enum MeasureCommand {
    static let lesionPrefix = "Lesão "
    /// Uma curvatura da coluna medida pelo ângulo de Cobb.
    static let curvePrefix = "Curvatura "
    static let nascetNames = ["Estenose (menor luz)", "Carótida distal"]
    static let hematomaNames = ["Hematoma A", "Hematoma B", "Hematoma C"]
    static let callosalAngleName = "Ângulo caloso"
    /// O IsiX numera os ângulos ("Ângulo 1"); sem número, é um que o complemento já mediu.
    static let plainAngleName = "Ângulo"

    /// O nome é de uma marca que um comando do complemento já usou?
    static func isLabelled(_ name: String) -> Bool {
        ViewerMeasures.isOtherMeasure(name) || nascetNames.contains(name) || hematomaNames.contains(name) || name.hasPrefix(lesionPrefix)
            || isAngleName(name)
    }

    /// O nome que o complemento dá a um ângulo?
    static func isAngleName(_ name: String) -> Bool {
        name == callosalAngleName || name == plainAngleName || name.hasPrefix(curvePrefix)
    }

    /// O que uma medida precisa saber do que está aberto.
    @MainActor struct Scene {
        /// A janela de série mais à frente, as do mesmo exame (com ela) e as de MPR.
        var front: IsiXViewer
        var viewers: [IsiXViewer]
        var reconstructions: [IsiXMPRWindow]
        /// A janela ativa é um MPR; a da série está atrás.
        var isReconstructionInFront = false
        /// O número da próxima lesão e o da próxima curvatura deste exame.
        var nextLesion = 1
        var nextCurve = 1
        /// As frases do exame de medidas que foram apagadas da imagem.
        var erased: [ReportEntry] = []
        /// O nome da série de uma janela.
        var name: @MainActor (IsiXViewer) -> String = { HeaderReader.name(of: $0, database: nil) }
        /// As regiões do exame; só é chamada quando a medida depende disso.
        var regions: @MainActor () -> [StudyRegion] = { [] }

        /// As imagens da janela ativa e, à parte, as outras à mostra do mesmo exame.
        func images() throws -> (active: [Drawing], others: [Drawing]) {
            let planes = ViewerMeasures.drawings(in: reconstructions, from: viewers)
            let beside = viewers.filter { $0.id != front.id }.compactMap { try? ViewerMeasures.drawing(in: $0) }
            let here = [try ViewerMeasures.drawing(in: front)]
            return isReconstructionInFront && !planes.isEmpty ? (planes, here + beside) : (here, beside + planes)
        }
    }

    /// Mede o que está desenhado na janela ativa: o que há de novo nela ou, sem nada novo, a medida já rotulada, que se refaz.
    /// Sem nada nela, vale o que há de novo em outra janela do exame, no MPR ou no corte de onde se rolou.
    static func run(_ scene: Scene) throws -> MeasureOutcome {
        let (active, others) = try scene.images(), readable = active.filter { $0.viewer != nil }
        if let outcome = try regrouped(active, scene) { return outcome }
        // Uma área e uma linha por medir: primeiro o que se desenhou por último, que o IsiX deixa selecionado.
        if let outcome = try area(in: readable, scene, where: { $0.isSelected && !ViewerMeasures.isMeasured($0) }) { return outcome }
        if let outcome = try new(in: active, others: others, isActive: true, scene) { return outcome }
        if let outcome = try area(in: readable, scene, where: { $0.isSelected || !ViewerMeasures.isMeasured($0) }) { return outcome }
        if let outcome = try area(in: active, scene, where: \.isSelected) { return outcome }
        let known = active.flatMap { $0.lines.map(\.roi) + $0.angles.map(\.roi) }.filter { isLabelled($0.name) }
        if let mark = known.first(where: \.isSelected) ?? known.first {
            var outcome = try again(mark, active, scene)
            outcome.isKnownMark = true
            return outcome
        }
        if let outcome = try area(in: active, scene, where: { _ in true }) { return outcome }
        if let outcome = try new(in: others, others: [], isActive: false, scene)
            ?? new(in: offScreen(scene.front), others: [], isActive: false, scene) { return outcome }
        if let outcome = try area(in: others.filter { $0.viewer != nil }, scene, where: { _ in true }) { return outcome }
        throw PluginFailure("Desenhe a medida (tecla L e arraste) e aperte G de novo. Uma linha ou duas: tamanho de lesão. Uma área (tecla E): densidade ou ADC. " + (isSpine(scene)
            ? "Uma linha em cada platô, no coronal ou no sagital, ou a ferramenta Ângulo de Cobb: Cobb."
            : "Linha média e um ponto (tecla P) no septo: desvio. Cornos frontais e crânio: Evans. Ferramenta Ângulo (tecla A) no coronal: "
                + "ângulo caloso.")
            + " No sagital, a linha de McRae e um ponto: tonsilas."
            + (scene.isReconstructionInFront ? " No MPR, os eixos prendem o clique: dê antes dois cliques no plano, que o ampliam sem eles." : ""))
    }

    /// Um ângulo em que faltou um clique. No MPR, o clique perto da linha de um eixo gira o eixo em vez de marcar o ponto: no ângulo
    /// caloso, é o do vértice, na linha média.
    private static func unfinished(_ mark: IsiXROI, _ scene: Scene) -> PluginFailure {
        PluginFailure((mark.kind == .angle ? "Neste ângulo falta um ponto: são três cliques, com o vértice no segundo."
            : "Neste ângulo de Cobb falta um ponto: são quatro cliques, dois em cada linha.") + (scene.isReconstructionInFront
            ? " No MPR, o clique em cima de um eixo não marca: apague este, esconda os eixos com a barra de espaço e desenhe de novo." : ""))
    }

    private static func isSpine(_ scene: Scene) -> Bool { scene.regions().contains(.spine) }

    /// A medida das marcas que ainda não têm nome nestas imagens; `nil` se não há nenhuma. Fora da janela ativa, o que não se
    /// reconhece também é `nil`: não é o que o usuário está olhando.
    private static func new(in images: [Drawing], others: [Drawing], isActive: Bool, _ scene: Scene) throws -> MeasureOutcome? {
        let lines = newLines(in: images)
        // Um ângulo e uma linha por medir: primeiro o que se desenhou por último, que o IsiX deixa selecionado.
        let angles = images.flatMap { image in image.angles.filter { !isLabelled($0.roi.name) }.map { (mark: $0, image: image) } }
        let isLineLast = lines.contains { $0.line.roi.isSelected }
        if let last = angles.first(where: { $0.mark.roi.isSelected }) ?? (isLineLast ? nil : angles.first) {
            return try angle(last.mark, in: last.image, among: images + others, scene)
        }
        // A última desenhada o IsiX deixa selecionada, e na frente da lista; no MPR, a de cada plano. Duas na mesma imagem são uma escolha.
        let selected = lines.filter(\.line.roi.isSelected)
        guard let last = selected.first(where: { one in isChoice(selected.filter { $0.isBeside(one) }) }) ?? selected.first ?? lines.first,
              let image = images.first(where: { $0.window == last.window && $0.cut == last.cut }) else {
            if isActive, let mark = images.flatMap(\.unfinished).first { throw unfinished(mark, scene) }
            return nil
        }
        // Mede-se o que há nessa imagem; as linhas das outras só entram se forem eixos da mesma lesão.
        let here = lines.filter { $0.isBeside(last) }, chosenHere = here.filter(\.line.roi.isSelected), isChosen = isChoice(chosenHere)
        let chosen = isChosen ? chosenHere : here, beside = images.filter { $0.window != image.window || $0.cut != image.cut }
        let points = image.points.filter { !isLabelled($0.roi.name) }
        if let outcome = try recognised(chosen, points, in: image, others: beside + others, isChosen: isChosen, scene) { return outcome }
        guard isActive else { return nil }
        throw PluginFailure("Não reconheci esta medida: \(describe(lines: chosen.count, points: points.count)) neste corte. "
            + (chosen.count > 2 ? "Selecione só as linhas de uma medida ou use" : "Use")
            + " a letra dela: N e depois M (linha média), I (Evans), H (hematoma), C (corpo caloso) ou S (estenose).")
    }

    /// Há duas destas linhas selecionadas na mesma imagem? Uma só pode ser a última desenhada ali, que fica selecionada sozinha.
    static func isChoice(_ selected: [ViewerMeasures.HematomaLine]) -> Bool {
        selected.indices.contains { i in selected.indices.contains { $0 > i && selected[$0].isBeside(selected[i]) } }
    }

    /// As linhas ainda sem medida que ficaram de fora: nenhuma some calada.
    static func leftOut(_ count: Int, _ one: String, _ many: String) -> String {
        count == 0 ? "" : count == 1 ? "\nNão entrou na medida: uma linha \(one)." : "\nNão entraram na medida: \(count) linhas \(many)."
    }

    /// Linhas de uma imagem, já medidas em separado (ou uma delas) e agora selecionadas juntas, ou a que ganhou ao lado o ponto ou a segunda
    /// linha de uma distância (tonsilas, linha média): valem como novas.
    private static func regrouped(_ images: [Drawing], _ scene: Scene) throws -> MeasureOutcome? {
        for image in images {
            let points = image.points.filter { !isLabelled($0.roi.name) }, added = image.lines.filter { !isLabelled($0.roi.name) }
            if let first = image.lines.first(where: { lesionNumber($0) != nil }), image.lines.count == 1 + added.count,
               points.count + added.count == 1 {
                let guess = MeasureGuess.of([first.segment] + added.map(\.segment), points: points.map(\.point), plane: image.plane,
                                            regions: scene.regions(), middle: image.geometry.center)
                if guess == .tonsils || guess == .midline {
                    return try recognised(([first] + added).map { piece($0, in: image) }, points, in: image, others: [], scene)
                }
            }
            let lines = image.lines.filter(\.roi.isSelected)
            guard lines.count >= 2, Set(lines.map(\.roi.name)).count > 1, lines.contains(where: { lesionNumber($0) != nil }),
                  lines.allSatisfy({ lesionNumber($0) != nil || !isLabelled($0.roi.name) }) else { continue }
            return try recognised(lines.map { piece($0, in: image) }, [], in: image, others: [], isChosen: true, scene)
        }
        return nil
    }

    /// A medida que estas linhas e estes pontos de uma imagem devem ser; `nil` se não for nenhuma das conhecidas. `isChosen`: quem mede
    /// selecionou as linhas.
    private static func recognised(_ lines: [ViewerMeasures.HematomaLine], _ points: [(roi: IsiXROI, point: Vec3)], in image: Drawing,
                                   others: [Drawing], isChosen: Bool = false, _ scene: Scene) throws -> MeasureOutcome? {
        let segments = lines.map(\.line.segment), regions = lines.count > 1 || !points.isEmpty ? scene.regions() : []
        let guess = MeasureGuess.of(segments, points: points.map(\.point), plane: image.plane, regions: regions, middle: image.geometry.center)
        if guess == nil, points.isEmpty, lines.count > 1 {
            // Duas linhas escolhidas são os diâmetros de uma lesão, mesmo sem se cruzar.
            if isChosen { return lines.count == 2 ? try lesion(lines, others: others, scene) : nil }
            return try nearest(lines, others: others, isSpine: regions.contains(.spine) && image.plane != .axial, scene)
        }
        switch guess {
        case .midline?: return try ViewerMeasures.midlineShift(lines.map(\.line), marks: points, isChosen: true, in: image.viewer)
        case .evans?: return try ViewerMeasures.evans(lines.map(\.line), in: image.viewer)
        case .callosal?: return try ViewerMeasures.callosalIndex(lines.map(\.line), in: image.viewer)
        case .cobb?: return try cobb(lines, scene)
        case .tonsils?: return try ViewerMeasures.tonsils(lines.map(\.line), marks: points, isChosen: true, in: image.viewer)
        case .lesion?: return try lesion(lines, others: others, scene)
        case nil: return nil
        }
    }

    /// Linhas longe umas das outras, no mesmo corte, são de lesões diferentes: mede-se a da última desenhada. Na coluna, no coronal e no
    /// sagital, duas linhas deitadas podem ser de platôs, e não se separam.
    private static func nearest(_ lines: [ViewerMeasures.HematomaLine], others: [Drawing], isSpine: Bool, _ scene: Scene) throws -> MeasureOutcome? {
        let segments = lines.map(\.line.segment), last = lines.firstIndex(where: \.line.roi.isSelected) ?? 0
        guard !isSpine || !MeasureGuess.hasEndplates(segments), let group = LesionResult.group(of: last, in: segments), group.count < lines.count,
              segments[last].lengthMM < 100 else { return nil }
        var outcome = try lesion(group.map { lines[$0] }, others: others, scene)
        let left = lines.count - group.count
        outcome.text += left == 1 ? "\nNeste corte há mais uma linha, longe desta: G de novo a mede." : "\nNeste corte há mais \(left) linhas, longe desta: G de novo as mede."
        return outcome
    }

    private static func describe(lines: Int, points: Int) -> String {
        let first = lines == 1 ? "uma linha" : "\(lines) linhas"
        return points == 0 ? first : first + (points == 1 ? " e um ponto" : " e \(points) pontos")
    }

    /// Refaz a medida de uma marca que já tem nome.
    private static func again(_ mark: IsiXROI, _ images: [Drawing], _ scene: Scene) throws -> MeasureOutcome {
        let name = mark.name
        if nascetNames.contains(name) { return try stenosis(scene, of: mark) }
        if hematomaNames.contains(name) { return try ViewerMeasures.hematoma(scene) }
        if name.hasPrefix(lesionPrefix), let number = Int(name.dropFirst(lesionPrefix.count)) {
            return try lesion(sameLesion(as: mark, labelledLines(name, scene)), number: number)
        }
        for image in images {
            guard let known = image.angles.first(where: { $0.roi.id == mark.id }) else { continue }
            let guess: AngleGuess = name == callosalAngleName ? .callosal : (name == plainAngleName ? .other : .cobb)
            return try angle(known, in: image, as: guess, scene)
        }
        if name.hasPrefix(curvePrefix), let number = Int(name.dropFirst(curvePrefix.count)) {
            return try cobb(labelledLines(name, scene), number: number, scene)
        }
        guard let image = images.first(where: { $0.lines.contains { $0.roi.id == mark.id } }) else { throw MeasureError.degenerate }
        if ViewerMeasures.evansNames.contains(name) { return try ViewerMeasures.evans(image.lines, in: image.viewer) }
        if ViewerMeasures.callosalNames.contains(name) { return try ViewerMeasures.callosalIndex(image.lines, in: image.viewer) }
        if ViewerMeasures.tonsilNames.contains(name) { return try ViewerMeasures.tonsils(image.lines, marks: image.points, in: image.viewer) }
        return try ViewerMeasures.midlineShift(image.lines, marks: image.points, in: image.viewer)
    }

    // MARK: a média de uma área

    /// A primeira área destas imagens que serve (o IsiX põe na frente a última desenhada ou clicada); com a do mesmo lugar do outro lado, a
    /// comparação.
    private static func area(in images: [Drawing], _ scene: Scene, where matches: (IsiXROI) -> Bool) throws -> MeasureOutcome? {
        guard let image = images.first(where: { $0.areas.contains(where: matches) }), let chosen = image.areas.first(where: matches) else { return nil }
        guard let viewer = image.viewer else {
            throw PluginFailure("No MPR, o IsiX não deixa o complemento ler os pixels: a média aparece na própria marca.")
        }
        let selected = image.areas.filter(\.isSelected)
        return try ViewerMeasures.area(chosen, among: selected.count == 2 && chosen.isSelected ? selected : image.areas,
                                       geometry: image.geometry, in: viewer, named: scene.name(viewer))
    }

    // MARK: uma medida pedida pela letra dela

    static func evans(_ scene: Scene) throws -> MeasureOutcome {
        try asked(scene) { try ViewerMeasures.evans($0.lines, in: $0.viewer) }
    }

    static func midline(_ scene: Scene) throws -> MeasureOutcome {
        try asked(scene) { try ViewerMeasures.midlineShift($0.lines, marks: $0.points, in: $0.viewer) }
    }

    /// O índice (quatro linhas no sagital médio) ou o ângulo (ferramenta Ângulo, no coronal), pelo que estiver desenhado.
    static func corpusCallosum(_ scene: Scene) throws -> MeasureOutcome {
        try asked(scene) { image in
            if image.lines.count < 4, let mark = image.angles.first(where: \.roi.isSelected) ?? image.angles.first {
                return try angle(mark, in: image, as: .callosal, scene)
            }
            return try ViewerMeasures.callosalIndex(image.lines, in: image.viewer)
        }
    }

    /// Mede na janela ativa; sem nada desenhado nela, na primeira das outras que servir.
    private static func asked(_ scene: Scene, _ measure: (Drawing) throws -> MeasureOutcome) throws -> MeasureOutcome {
        let (active, others) = try scene.images()
        let drawn = active.contains { !$0.isEmpty } ? active : others
        var problem: Error?
        for image in drawn where !image.isEmpty {
            do { return try measure(image) } catch { problem = problem ?? error }
        }
        if let problem { throw problem }
        return try measure(active[0])
    }

    // MARK: ângulos

    private static func angle(_ mark: MeasuredAngle, in image: Drawing, among images: [Drawing] = [], as known: AngleGuess? = nil,
                              _ scene: Scene) throws -> MeasureOutcome {
        guard let opening = Geometry.opening(mark.first, mark.second), let acute = Geometry.acuteAngle(mark.first, mark.second) else {
            throw MeasureError.degenerate
        }
        // A mesma série em duas janelas mostra a mesma marca duas vezes: as duas ficam com o nome.
        func label(_ name: String) {
            ViewerMeasures.rename(mark.roi, to: name, in: image.viewer)
            for other in images {
                for twin in other.angles where twin.roi.id != mark.roi.id && ViewerMeasures.isSameLine(twin.first, mark.first)
                    && ViewerMeasures.isSameLine(twin.second, mark.second) { ViewerMeasures.rename(twin.roi, to: name, in: other.viewer) }
            }
        }
        switch known ?? AngleGuess.of(isTwoLines: mark.isTwoLines, degrees: opening, plane: image.plane, regions: scene.regions()) {
        case .callosal:
            let result = CallosalAngleResult(angleDegrees: opening, tiltDegrees: image.tiltFromCoronal), styled = ClinicPhrases.callosalAngle(result)
            label(callosalAngleName)
            return MeasureOutcome(title: callosalAngleName, text: [result.summary, result.warning].compactMap { $0 }.joined(separator: "\n"),
                                  entry: ReportEntry(kind: .callosalAngle, sentence: styled[.sabin] ?? result.summary, warning: result.warning,
                                                     styled: styled, value: result.value))
        case .cobb:
            let place = curvePlace(mark.first, mark.second, in: image.viewer, normal: image.geometry.normal)
            let known = Self.number(mark.roi.name, after: curvePrefix), old = known == nil ? erased(.cobb, at: place, scene) : nil
            let number = known ?? old?.number ?? scene.nextCurve
            label(curvePrefix + "\(number)")
            return cobb(degrees: Geometry.cobbAngle(mark.first, mark.second) ?? acute, number: number, at: place, scene).replacing(old)
        case .other:
            // Nenhuma frase: o complemento não sabe de que é o ângulo.
            let value = Fmt.degrees(mark.isTwoLines ? acute : opening)
            label(plainAngleName)
            return MeasureOutcome(title: plainAngleName, text: mark.isTwoLines ? "\(value) (do outro lado, \(Fmt.degrees(180 - acute)))" : value,
                                  copyText: value)
        }
    }

    /// Cobb com uma linha em cada platô.
    private static func cobb(_ lines: [ViewerMeasures.HematomaLine], number: Int, _ scene: Scene) throws -> MeasureOutcome {
        guard lines.count == 2 else { throw MeasureError.needsTwoLines(found: lines.count) }
        guard let degrees = Geometry.cobbAngle(lines[0].line.segment, lines[1].line.segment) else { throw MeasureError.degenerate }
        for item in lines { ViewerMeasures.rename(item.line.roi, to: curvePrefix + "\(number)", in: item.viewer) }
        let place = curvePlace(lines[0].line.segment, lines[1].line.segment, in: lines[0].viewer, normal: lines[0].line.normal)
        return cobb(degrees: degrees, number: number, at: place, scene)
    }

    /// O mesmo, com linhas ainda sem nome (ou que eram de lesões): a curva é a que foi apagada no mesmo lugar ou uma nova.
    private static func cobb(_ lines: [ViewerMeasures.HematomaLine], _ scene: Scene) throws -> MeasureOutcome {
        guard lines.count == 2 else { throw MeasureError.needsTwoLines(found: lines.count) }
        let place = curvePlace(lines[0].line.segment, lines[1].line.segment, in: lines[0].viewer, normal: lines[0].line.normal)
        let old = erased(.cobb, at: place, scene)
        return try cobb(lines, number: old?.number ?? scene.nextCurve, scene).replacing(old)
    }

    /// Uma curva refeita muda pouco de nível: até um quarto da altura entre os dois platôs.
    private static func curvePlace(_ first: Segment, _ second: Segment, in viewer: IsiXViewer?, normal: Vec3) -> MeasurePlace {
        MeasurePlace(center: Geometry.center([first, second]),
                     reach: max(10, (Geometry.center([first]) - Geometry.center([second])).length / 4),
                     series: series(of: viewer), normal: normal, isPlanar: true)
    }

    private static func series(of viewer: IsiXViewer?) -> String? { viewer.flatMap { try? $0.series().seriesInstanceUID } }

    /// A frase de uma medida deste tipo que foi apagada neste mesmo lugar: a nova toma o número e o lugar dela.
    private static func erased(_ kind: ReportEntry.Kind, at place: MeasurePlace, _ scene: Scene) -> ReportEntry? {
        scene.erased.first { $0.kind == kind && $0.place?.isSame(as: place) == true }
    }

    /// Copia só "32°", para pôr no meio da frase ditada, em que o usuário diz os níveis.
    private static func cobb(degrees: Double, number: Int, at place: MeasurePlace, _ scene: Scene) -> MeasureOutcome {
        let value = Fmt.degrees(degrees), modality = (try? scene.front.series().modality)?.uppercased() ?? ""
        let note = ["CT", "MR"].contains(modality) ? "\nMedido deitado: em pé, a curvatura costuma ser maior." : ""
        return MeasureOutcome(title: number > 1 ? "Ângulo de Cobb, curvatura \(number)" : "Ângulo de Cobb", text: value + note, copyText: value,
                              entry: ReportEntry(kind: .cobb, sentence: "Ângulo de Cobb de \(value).", styled: ClinicPhrases.cobb(value),
                                                 number: number, numbered: ClinicPhrases.cobb(value, number: number), value: value, place: place))
    }

    // MARK: lesão

    private static func piece(_ line: MeasuredLine, in image: Drawing) -> ViewerMeasures.HematomaLine {
        ViewerMeasures.HematomaLine(line: line, viewer: image.viewer, window: image.window, cut: image.cut)
    }

    /// As linhas ainda sem nome destas imagens, cada uma uma vez.
    private static func newLines(in images: [Drawing]) -> [ViewerMeasures.HematomaLine] {
        var found: [ViewerMeasures.HematomaLine] = []
        for image in images {
            for line in image.lines where !isLabelled(line.roi.name) {
                let item = piece(line, in: image)
                if !found.contains(where: { ViewerMeasures.isSame($0, item) }) { found.append(item) }
            }
        }
        return found
    }

    /// Um corte que não está à mostra, se só ele, na série, tem marcas ainda sem nome.
    private static func offScreen(_ viewer: IsiXViewer) -> [Drawing] {
        var found: [Drawing] = []
        for slice in 0..<((try? viewer.series().sliceCount) ?? 0) where (try? viewer.rois(slice: slice))?.isEmpty == false {
            guard let image = try? ViewerMeasures.drawing(in: viewer, slice: slice),
                  (image.lines.map(\.roi) + image.angles.map(\.roi)).contains(where: { !isLabelled($0.name) }) else { continue }
            found.append(image)
        }
        return found.count == 1 ? found : []
    }

    /// O número de uma marca com um dos nossos nomes: "Lesão 2" é 2.
    private static func number(_ name: String, after prefix: String) -> Int? {
        name.hasPrefix(prefix) ? Int(name.dropFirst(prefix.count)) : nil
    }

    private static func lesionNumber(_ line: MeasuredLine) -> Int? { number(line.roi.name, after: lesionPrefix) }

    /// Os números das lesões e das curvaturas marcadas nas séries abertas do exame e nos planos à mostra do MPR delas.
    static func numbersInUse(in viewers: [IsiXViewer], _ reconstructions: [IsiXMPRWindow]) -> (lesions: Set<Int>, curves: Set<Int>) {
        var names: Set<String> = []
        for viewer in viewers {
            for slice in 0..<((try? viewer.series().sliceCount) ?? 0) { names.formUnion(((try? viewer.rois(slice: slice)) ?? []).map(\.name)) }
        }
        for image in ViewerMeasures.drawings(in: reconstructions, from: viewers) {
            names.formUnion(image.lines.map(\.roi.name) + image.angles.map(\.roi.name))
        }
        return (Set(names.compactMap { number($0, after: lesionPrefix) }), Set(names.compactMap { number($0, after: curvePrefix) }))
    }

    /// As linhas de todos os cortes do exame aberto e as dos planos à mostra no MPR que respondem a `isWanted`, cada uma uma vez.
    private static func everyLine(_ scene: Scene, where isWanted: (String) -> Bool) -> [ViewerMeasures.HematomaLine] {
        var found: [ViewerMeasures.HematomaLine] = []
        func add(_ item: ViewerMeasures.HematomaLine) {
            if isWanted(item.line.roi.name), !found.contains(where: { ViewerMeasures.isSame($0, item) }) { found.append(item) }
        }
        for viewer in scene.viewers {
            for slice in 0..<((try? viewer.series().sliceCount) ?? 0) {
                for line in (try? ViewerMeasures.lines(in: viewer, slice: slice)) ?? [] {
                    add(ViewerMeasures.HematomaLine(line: line, viewer: viewer, window: viewer.id.rawValue, cut: "\(line.roi.phase)/\(line.roi.slice)"))
                }
            }
        }
        for image in ViewerMeasures.drawings(in: scene.reconstructions, from: scene.viewers) { image.lines.forEach { add(piece($0, in: image)) } }
        return found
    }

    private static func labelledLines(_ name: String, _ scene: Scene) -> [ViewerMeasures.HematomaLine] { everyLine(scene) { $0 == name } }

    /// Das linhas com o mesmo número, as da lesão desta marca. As marcas ficam guardadas no IsiX: duas lesões, medidas em dias e séries
    /// diferentes, podem ter o mesmo.
    private static func sameLesion(as mark: IsiXROI, _ lines: [ViewerMeasures.HematomaLine]) -> [ViewerMeasures.HematomaLine] {
        guard let one = lines.first(where: { $0.line.roi.id == mark.id }) else { return lines }
        var pieces = lines.filter { $0.isBeside(one) }
        for item in lines where !item.isBeside(one) && LesionResult.completes(pieces.map(\.line.axis), with: [item.line.axis]) { pieces.append(item) }
        return pieces
    }

    /// Linhas ainda sem nome, ou já medidas em separado e agora juntas. O número é o da lesão que elas completam, o da que foi apagada
    /// no mesmo lugar ou o próximo.
    private static func lesion(_ lines: [ViewerMeasures.HematomaLine], others: [Drawing], _ scene: Scene) throws -> MeasureOutcome {
        if let number = lines.compactMap({ lesionNumber($0.line) }).min() { return try lesion(lines, number: number) }
        var pieces = lines, rest = newLines(in: others).filter { other in !lines.contains { ViewerMeasures.isSame($0, other) } }
        /// Os eixos que faltam podem estar em outra janela do exame ou no MPR: entram os que passam pela lesão.
        func join(isMeasured: Bool) {
            for item in rest where LesionResult.completes(pieces.map(\.line.axis), with: [item.line.axis], isMeasured: isMeasured) { pieces.append(item) }
            rest.removeAll { item in pieces.contains { ViewerMeasures.isSame($0, item) } }
        }
        func noted(_ outcome: MeasureOutcome) -> MeasureOutcome {
            var new = outcome
            let place = rest.allSatisfy { $0.viewer == nil } ? "do MPR" : "de outra janela"
            new.text += leftOut(rest.count, place + ", que não passa por esta lesão", place + ", que não passam por esta lesão")
            return new
        }
        let known = Dictionary(grouping: everyLine(scene) { number($0, after: lesionPrefix) != nil }) { lesionNumber($0.line) ?? 0 }
        if let (number, before) = known.sorted(by: { $0.key > $1.key })
            .first(where: { LesionResult.completes($0.value.map(\.line.axis), with: pieces.map(\.line.axis)) }) {
            pieces = before + pieces
            join(isMeasured: true)
            return noted(try lesion(pieces, number: number))
        }
        join(isMeasured: false)
        let old = erased(.lesion, at: lesionPlace(pieces), scene)
        return noted(try lesion(pieces, number: old?.number ?? scene.nextLesion).replacing(old))
    }

    private static func lesionPlace(_ pieces: [ViewerMeasures.HematomaLine]) -> MeasurePlace {
        let lines = pieces.map(\.line.segment)
        return MeasurePlace(center: Geometry.center(lines), reach: LesionResult.reach(lines), series: series(of: pieces.first?.viewer),
                            normal: pieces.first?.line.normal ?? Vec3(x: 0, y: 0, z: 1))
    }

    /// Copia só "2,3 x 1,8 cm", para pôr no meio da frase ditada; a frase inteira vai para o texto do exame.
    private static func lesion(_ lines: [ViewerMeasures.HematomaLine], number: Int) throws -> MeasureOutcome {
        let pieces = ViewerMeasures.sameCutFirst(lines), result = try LesionResult(segments: pieces.map(\.line.segment))
        for item in pieces { ViewerMeasures.rename(item.line.roi, to: lesionPrefix + "\(number)", in: item.viewer) }
        var text = result.fragment
        if let volume = result.volumeML { text += "\nVolume estimado (A x B x C x 0,52): \(Fmt.number(volume, decimals: 1)) mL. Se for hematoma, N e depois H." }
        if let warning = result.warning { text += "\n" + warning }
        return MeasureOutcome(title: number > 1 ? "Lesão \(number)" : "Tamanho da lesão", text: text, copyText: result.fragment,
                              entry: ReportEntry(kind: .lesion, sentence: "Lesão medindo \(result.fragment).", warning: result.warning,
                                                 styled: result.styled(), number: number, numbered: result.styled(number: number),
                                                 value: result.fragment, place: lesionPlace(pieces)))
    }

    // MARK: estenose da carótida

    /// Duas linhas sem outro nome, em qualquer corte do exame aberto ou no MPR: a menor é a luz na estenose; a maior, a
    /// carótida distal. Com outras linhas por perto, valem as duas selecionadas. Com `mark`, refaz a medida dessa marca.
    static func stenosis(_ scene: Scene, of mark: IsiXROI? = nil) throws -> MeasureOutcome {
        let fresh = everyLine(scene) { !isLabelled($0) }, named = everyLine(scene, where: nascetNames.contains)
        let selected = fresh.filter { $0.line.roi.isSelected }, pair = selected.count == 2 ? selected : try carotid(fresh, named, mark)
        guard NascetResult.areSameCarotid(pair[0].line.segment, pair[1].line.segment) else {
            throw PluginFailure("As duas linhas estão em lados diferentes do pescoço: a menor luz e a carótida distal são da mesma artéria. "
                + "Se houver outras, selecione só as duas.")
        }
        let result = try NascetResult(pair[0].line.segment, pair[1].line.segment, isPlaced: pair.allSatisfy(\.line.isPlaced))
        let byLength = pair.sorted { $0.line.segment.lengthMM < $1.line.segment.lengthMM }
        for (item, name) in zip(byLength, nascetNames) { ViewerMeasures.rename(item.line.roi, to: name, in: item.viewer) }
        let sentences = result.sentences(), left = selected.count == 2 && !isChoice(selected) ? fresh.count - 2 : 0
        let text = [result.summary, result.placeNote].compactMap { $0 }.joined(separator: "\n") + leftOut(left, "que não está selecionada", "que não estão selecionadas")
        return MeasureOutcome(title: "Estenose carotídea (NASCET)", text: text,
                              entry: ReportEntry(kind: .nascet, sentence: sentences[.dfStar] ?? "", warning: result.warning,
                                                 styled: sentences, number: result.number))
    }

    /// As duas linhas de uma carótida. O exame pode ter as dos dois lados, e uma linha nova só se junta à antiga do lado dela.
    private static func carotid(_ fresh: [ViewerMeasures.HematomaLine], _ named: [ViewerMeasures.HematomaLine],
                                _ mark: IsiXROI?) throws -> [ViewerMeasures.HematomaLine] {
        func beside(_ line: ViewerMeasures.HematomaLine) -> [ViewerMeasures.HematomaLine] {
            named.filter { NascetResult.areSameCarotid($0.line.segment, line.line.segment) }
        }
        if fresh.count == 2 { return fresh }
        if fresh.count == 1 {
            // Uma das duas foi apagada e desenhada de novo.
            let old = beside(fresh[0])
            if old.count == 1 { return fresh + old }
            if !named.isEmpty {
                throw PluginFailure("Há uma linha nova e falta a outra: o NASCET usa a menor luz na estenose e a carótida interna distal normal, acima do bulbo.")
            }
        }
        if fresh.isEmpty, let one = named.first(where: { $0.line.roi.id == mark?.id }) ?? named.first(where: \.line.roi.isSelected) ?? named.first {
            let pair = beside(one)
            if pair.count == 2, pair.count == named.count || mark != nil || one.line.roi.isSelected { return pair }
            if named.count > 2 { throw PluginFailure("Este exame já tem a medida das duas carótidas: selecione uma linha da que quer refazer.") }
        }
        throw PluginFailure("NASCET precisa de duas linhas neste exame: a menor luz na estenose e a carótida interna distal normal, "
            + "acima do bulbo. Encontrei \(fresh.count). Se houver outras, selecione só as duas.")
    }
}
