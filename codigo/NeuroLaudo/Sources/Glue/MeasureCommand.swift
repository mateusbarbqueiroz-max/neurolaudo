//  NeuroLaudo — "Medir": uma tecla para todas as medidas. Reconhece a medida pelas linhas desenhadas.

import Foundation
import IsiXPluginKit

@MainActor enum MeasureCommand {
    static let lesionPrefix = "Lesão "
    static let nascetNames = ["Estenose (menor luz)", "Carótida distal"]
    static let hematomaNames = ["Hematoma A", "Hematoma B", "Hematoma C"]

    /// O nome é de uma linha que um comando do complemento já usou?
    static func isLabelled(_ name: String) -> Bool {
        ViewerMeasures.otherMeasureNames.contains(name) || nascetNames.contains(name) || hematomaNames.contains(name)
            || name.hasPrefix(lesionPrefix)
    }

    /// Mede o que está desenhado no corte da frente. Valem primeiro as linhas novas; sem nenhuma, refaz a medida já rotulada.
    /// `lesionNumber`: o número da próxima lesão deste exame.
    static func run(front: IsiXViewer, viewers: [IsiXViewer], reconstructions: [IsiXMPRWindow], lesionNumber: Int) throws -> MeasureOutcome {
        let all = try ViewerMeasures.lines(in: front)
        let points = try ViewerMeasures.points(in: front)
        let fresh = all.filter { !isLabelled($0.roi.name) }
        let freshPoints = points.filter { !isLabelled($0.roi.name) }
        if fresh.isEmpty, let known = all.first(where: { isLabelled($0.roi.name) }) {
            var outcome = try again(known.roi.name, front: front, viewers: viewers, reconstructions: reconstructions)
            outcome.isKnownMark = true
            return outcome
        }
        // Selecionar duas ou mais linhas, sem ser todas, é escolher. (A última desenhada fica selecionada sozinha.)
        let selected = fresh.filter(\.roi.isSelected)
        let chosen = selected.count >= 2 && selected.count < fresh.count ? selected : fresh
        let plane = try plane(of: front)
        guard !chosen.isEmpty else {
            // Nada no corte da frente: talvez as linhas estejam no MPR, em outra janela do exame ou no corte de onde se rolou.
            var pieces = freshLines(in: viewers, reconstructions: reconstructions)
            if pieces.isEmpty { pieces = freshLinesOffScreen(in: front) }
            if (1...3).contains(pieces.count) { return try lesion(pieces, number: lesionNumber) }
            throw PluginFailure("Desenhe a medida (tecla L e arraste) e aperte G de novo. Uma linha ou duas: tamanho de lesão. "
                + "Linha média e um ponto no septo: desvio. Cornos frontais e crânio: Evans.")
        }
        switch MeasureGuess.of(chosen.map(\.segment), points: freshPoints.count, plane: plane) {
        case .midline?: return try ViewerMeasures.midlineShift(in: front, lines: chosen, marks: freshPoints)
        case .evans?: return try ViewerMeasures.evans(in: front, lines: chosen)
        case .callosal?: return try ViewerMeasures.callosalIndex(in: front, lines: chosen)
        case .lesion?:
            var pieces = chosen.map { piece($0, viewer: front) }
            // Três diâmetros: dois em um corte e um em outro plano (outra janela do exame ou o MPR), com qualquer deles na frente.
            if pieces.count < 3 {
                let others = freshLines(in: viewers.filter { $0.id != front.id }, reconstructions: reconstructions)
                    .filter { other in !pieces.contains { ViewerMeasures.isSame($0, other) } }
                let isCrossed = others.count == 2 && others[0].window == others[1].window && others[0].cut == others[1].cut
                if pieces.count == 2, others.count == 1 { pieces = longestFirst(pieces) + others }
                if pieces.count == 1, isCrossed { pieces = longestFirst(others) + pieces }
            }
            return try lesion(pieces, number: lesionNumber)
        case nil:
            throw PluginFailure("Não reconheci esta medida: \(describe(lines: chosen.count, points: freshPoints.count)) neste corte. "
                + "Use a letra da medida: N e depois M (linha média), I (Evans), H (hematoma), C (corpo caloso) ou S (estenose).")
        }
    }

    private static func describe(lines: Int, points: Int) -> String {
        let first = lines == 1 ? "uma linha" : "\(lines) linhas"
        return points == 0 ? first : first + (points == 1 ? " e um ponto" : " e \(points) pontos")
    }

    static func plane(of viewer: IsiXViewer) throws -> ImagePlane? {
        let g = try viewer.geometry()
        return ImagePlane.of(row: Vec3(g.rowDirection), column: Vec3(g.columnDirection))
    }

    /// Refaz a medida cujas linhas já têm nome.
    private static func again(_ name: String, front: IsiXViewer, viewers: [IsiXViewer],
                              reconstructions: [IsiXMPRWindow]) throws -> MeasureOutcome {
        if nascetNames.contains(name) { return try stenosis(front: front, viewers: viewers) }
        if hematomaNames.contains(name) { return try ViewerMeasures.hematoma(in: viewers, reconstructions: reconstructions) }
        if name.hasPrefix(lesionPrefix), let number = Int(name.dropFirst(lesionPrefix.count)) {
            return try lesion(labelledLines(name, in: viewers), number: number)
        }
        if ["Cornos frontais", "Crânio (interno)"].contains(name) { return try ViewerMeasures.evans(in: front) }
        if ["Corpo caloso (AP)", "Espessura"].contains(name) { return try ViewerMeasures.callosalIndex(in: front) }
        return try ViewerMeasures.midlineShift(in: front)
    }

    // MARK: lesão

    private static func piece(_ line: MeasuredLine, viewer: IsiXViewer) -> ViewerMeasures.HematomaLine {
        ViewerMeasures.HematomaLine(line: line, viewer: viewer, window: viewer.id.rawValue, cut: "\(line.roi.phase)/\(line.roi.slice)")
    }

    /// As linhas ainda sem nome dos cortes à mostra e dos planos do MPR, cada uma uma vez.
    private static func freshLines(in viewers: [IsiXViewer], reconstructions: [IsiXMPRWindow]) -> [ViewerMeasures.HematomaLine] {
        var found: [ViewerMeasures.HematomaLine] = []
        for viewer in viewers {
            for line in (try? ViewerMeasures.lines(in: viewer)) ?? [] where !isLabelled(line.roi.name) {
                let item = piece(line, viewer: viewer)
                if !found.contains(where: { ViewerMeasures.isSame($0, item) }) { found.append(item) }
            }
        }
        for item in ViewerMeasures.reconstructionLines(in: reconstructions, from: viewers).lines
        where !isLabelled(item.line.roi.name) && !found.contains(where: { ViewerMeasures.isSame($0, item) }) {
            found.append(item)
        }
        return found
    }

    /// As linhas sem nome de um corte que não está à mostra, se só um corte da série as tem.
    private static func freshLinesOffScreen(in viewer: IsiXViewer) -> [ViewerMeasures.HematomaLine] {
        var bySlice: [Int: [ViewerMeasures.HematomaLine]] = [:]
        for slice in 0..<((try? viewer.series().sliceCount) ?? 0) {
            let fresh = ((try? ViewerMeasures.lines(in: viewer, slice: slice)) ?? []).filter { !isLabelled($0.roi.name) }
            if !fresh.isEmpty { bySlice[slice] = fresh.map { piece($0, viewer: viewer) } }
        }
        return bySlice.count == 1 ? bySlice.values.first ?? [] : []
    }

    private static func longestFirst(_ pieces: [ViewerMeasures.HematomaLine]) -> [ViewerMeasures.HematomaLine] {
        pieces.sorted { $0.line.segment.lengthMM > $1.line.segment.lengthMM }
    }

    /// Os números das lesões marcadas nas séries abertas do exame.
    static func lesionNumbers(in viewers: [IsiXViewer]) -> Set<Int> {
        var found: Set<Int> = []
        for viewer in viewers {
            for slice in 0..<((try? viewer.series().sliceCount) ?? 0) {
                for roi in (try? viewer.rois(slice: slice)) ?? [] where roi.name.hasPrefix(lesionPrefix) {
                    if let number = Int(roi.name.dropFirst(lesionPrefix.count)) { found.insert(number) }
                }
            }
        }
        return found
    }

    private static func labelledLines(_ name: String, in viewers: [IsiXViewer]) -> [ViewerMeasures.HematomaLine] {
        var found: [ViewerMeasures.HematomaLine] = []
        for viewer in viewers {
            for slice in 0..<((try? viewer.series().sliceCount) ?? 0) {
                for line in (try? ViewerMeasures.lines(in: viewer, slice: slice)) ?? [] where line.roi.name == name {
                    let item = piece(line, viewer: viewer)
                    if !found.contains(where: { ViewerMeasures.isSame($0, item) }) { found.append(item) }
                }
            }
        }
        return found
    }

    /// Copia só "2,3 x 1,8 cm", para pôr no meio da frase ditada; a frase inteira vai para o texto do exame.
    private static func lesion(_ pieces: [ViewerMeasures.HematomaLine], number: Int) throws -> MeasureOutcome {
        let result = try LesionResult(segments: pieces.map(\.line.segment))
        for item in pieces { if let viewer = item.viewer { ViewerMeasures.rename(item.line.roi, to: lesionPrefix + "\(number)", in: viewer) } }
        var text = result.fragment
        if let volume = result.volumeML { text += "\nVolume estimado (A x B x C x 0,52): \(Fmt.number(volume, decimals: 1)) mL. Se for hematoma, N e depois H." }
        if let warning = result.warning { text += "\n" + warning }
        let ends = pieces.flatMap { [$0.line.segment.start, $0.line.segment.end] }
        let center = ends.reduce(Vec3(x: 0, y: 0, z: 0), +) * (1 / Double(ends.count))
        return MeasureOutcome(title: number > 1 ? "Lesão \(number)" : "Tamanho da lesão", text: text, copyText: result.fragment,
                              entry: ReportEntry(kind: .lesion, sentence: "Lesão medindo \(result.fragment).", warning: result.warning,
                                                 styled: result.styled(), number: number, numbered: result.styled(number: number),
                                                 value: result.fragment), center: center)
    }

    // MARK: estenose da carótida

    /// Duas linhas sem outro nome, em qualquer corte do exame aberto: a menor é a luz na estenose; a maior, a carótida
    /// distal. Com outras linhas por perto, valem as duas selecionadas ou as duas já com o nome da medida.
    static func stenosis(front: IsiXViewer, viewers: [IsiXViewer]) throws -> MeasureOutcome {
        var fresh: [ViewerMeasures.HematomaLine] = []
        var named: [ViewerMeasures.HematomaLine] = []
        for viewer in viewers {
            for slice in 0..<((try? viewer.series().sliceCount) ?? 0) {
                for line in (try? ViewerMeasures.lines(in: viewer, slice: slice)) ?? [] {
                    let item = piece(line, viewer: viewer)
                    if nascetNames.contains(line.roi.name) {
                        if !named.contains(where: { ViewerMeasures.isSame($0, item) }) { named.append(item) }
                    } else if !isLabelled(line.roi.name), !fresh.contains(where: { ViewerMeasures.isSame($0, item) }) {
                        fresh.append(item)
                    }
                }
            }
        }
        let selected = fresh.filter { $0.line.roi.isSelected }
        guard let pair = [selected, fresh, named].first(where: { $0.count == 2 }) else {
            throw PluginFailure("NASCET precisa de duas linhas neste exame: a menor luz na estenose e a carótida interna distal normal, "
                + "acima do bulbo. Encontrei \(fresh.count). Se houver outras, selecione só as duas.")
        }
        let result = try NascetResult(pair[0].line.segment, pair[1].line.segment)
        let byLength = pair.sorted { $0.line.segment.lengthMM < $1.line.segment.lengthMM }
        for (item, name) in zip(byLength, nascetNames) { if let viewer = item.viewer { ViewerMeasures.rename(item.line.roi, to: name, in: viewer) } }
        let sentences = result.sentences()
        return MeasureOutcome(title: "Estenose carotídea (NASCET)", text: result.summary,
                              entry: ReportEntry(kind: .nascet, sentence: sentences[.dfStar] ?? "",
                                                 warning: result.suggestsNearOcclusion ? result.summary : nil,
                                                 styled: sentences, number: result.side == .left ? 2 : 1))
    }
}
