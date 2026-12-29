//  NeuroLaudo — lê as medidas que o usuário desenhou no visualizador e entrega
//  ao núcleo de cálculo. Sem interface: o resultado é texto, mostrado por quem chama.

import Foundation
import IsiXPluginKit

/// O resultado de um comando, pronto para mostrar e para colar no laudo.
struct MeasureOutcome: Equatable, Sendable {
    var title: String
    var text: String
    /// O que é copiado. `nil`: nada em um aviso, o texto inteiro em uma janela. Vazio: nada.
    var copyText: String? = nil
    /// A frase que entra no texto para o laudo do exame, se o comando mediu algo.
    var entry: ReportEntry? = nil
    var style = Style.notice
    /// O centro do que foi medido, no corpo do paciente.
    var center: Vec3? = nil
    /// As linhas já tinham nome: foram medidas antes, talvez em outro dia.
    var isKnownMark = false
    /// Falso para o que chega sem ninguém ter pedido agora: a janela aparece, e as teclas continuam onde estavam.
    var takesKeys = true

    /// Como o resultado aparece.
    enum Style: Equatable, Sendable {
        /// Aviso sobre a imagem, que copia sozinho, não pede clique e some.
        case notice
        /// O comando não deu certo: aviso que diz o que fazer; nada é copiado.
        case problem
        /// Texto longo, em janela, com os botões Copiar e Fechar.
        case window
    }

    /// O que vai para a área de transferência, se algo vai.
    var copied: String? {
        let text = style == .window ? copyText ?? self.text : copyText
        return style == .problem || text?.isEmpty != false ? nil : text
    }

    /// Este resultado com o da mesma medida no exame anterior.
    func compared(with before: MeasureOutcome, on date: String?) -> MeasureOutcome {
        guard let old = before.entry, let value = old.value, let entry = entry?.compared(with: old, on: date) else { return self }
        var both = self
        both.entry = entry
        both.text += "\n" + (date.map { "Em " + $0 } ?? "No exame anterior") + ": \(value)"
        // O pedaço que vai para o meio da frase ditada leva a medida anterior entre parênteses.
        if let copyText, !copyText.isEmpty { both.copyText = "\(copyText) (\(value) \(date.map { "em " + $0 } ?? "no exame anterior"))" }
        return both
    }

    static func problem(_ title: String, _ text: String) -> MeasureOutcome {
        MeasureOutcome(title: title, text: text, copyText: "", style: .problem)
    }
}

extension Vec3 {
    init(_ v: IsiXVector3) {
        self.init(x: v.x, y: v.y, z: v.z)
    }
}

/// Uma linha de medida do visualizador e seu segmento em coordenadas do paciente.
struct MeasuredLine: Sendable {
    var roi: IsiXROI
    var segment: Segment
}

@MainActor enum ViewerMeasures {
    /// As linhas de medida do corte atual, ou do corte `slice`.
    static func lines(in viewer: IsiXViewer, slice: Int? = nil) throws -> [MeasuredLine] {
        let rois = try viewer.rois(slice: slice)
        guard rois.contains(where: { $0.kind == .line }) else { return [] }
        let geometry = try viewer.geometry(slice: slice)
        return rois.compactMap { measured($0, geometry: geometry) }
    }

    private static func measured(_ roi: IsiXROI, geometry: IsiXImageGeometry) -> MeasuredLine? {
        guard roi.kind == .line else { return nil }
        let ends = endpoints(of: roi, geometry: geometry)
        guard ends.count >= 2, let first = ends.first, let last = ends.last else { return nil }
        return MeasuredLine(roi: roi, segment: Segment(start: first, end: last))
    }

    /// Os pontos (ROI de ponto) do corte atual.
    static func points(in viewer: IsiXViewer) throws -> [(roi: IsiXROI, point: Vec3)] {
        let geometry = try viewer.geometry()
        return try viewer.rois().compactMap { roi in
            guard roi.kind == .point, let point = endpoints(of: roi, geometry: geometry).first else { return nil }
            return (roi, point)
        }
    }

    /// Coordenadas do paciente de uma ROI; se o visualizador não as deu, calcula
    /// pelos pixels e pela geometria da imagem.
    private static func endpoints(of roi: IsiXROI, geometry: IsiXImageGeometry) -> [Vec3] {
        if roi.patientPoints.count == roi.points.count, !roi.patientPoints.isEmpty {
            return roi.patientPoints.map(Vec3.init)
        }
        return roi.points.map { Vec3(geometry.patientPoint(of: $0)) }
    }

    /// As duas linhas que valem: as duas selecionadas, se houver exatamente duas
    /// selecionadas; senão, as duas únicas do corte (ou de `lines`).
    static func twoLines(in viewer: IsiXViewer, lines given: [MeasuredLine]? = nil) throws -> (MeasuredLine, MeasuredLine) {
        let all = try given ?? lines(in: viewer)
        let selected = all.filter(\.roi.isSelected)
        if selected.count == 2 { return (selected[0], selected[1]) }
        guard all.count == 2 else { throw MeasureError.needsTwoLines(found: all.count) }
        return (all[0], all[1])
    }

    static func rename(_ roi: IsiXROI, to name: String, in viewer: IsiXViewer) {
        // Rotular a medida na imagem é um extra: se falhar, o resultado continua valendo.
        _ = try? viewer.updateROI(roi.id, IsiXROIUpdate(name: name))
    }

    // MARK: Índice de Evans

    static func evans(in viewer: IsiXViewer, lines given: [MeasuredLine]? = nil) throws -> MeasureOutcome {
        let (a, b) = try twoLines(in: viewer, lines: given)
        let result = try NeuroMeasures.evans(a.segment, b.segment)
        let horns = a.segment.lengthMM <= b.segment.lengthMM ? a : b
        let skull = a.segment.lengthMM <= b.segment.lengthMM ? b : a
        rename(horns.roi, to: "Cornos frontais", in: viewer)
        rename(skull.roi, to: "Crânio (interno)", in: viewer)
        return MeasureOutcome(title: "Índice de Evans", text: result.summary,
                              entry: ReportEntry(kind: .evans, sentence: result.summary, styled: ClinicPhrases.evans(result),
                                                 value: Fmt.number(result.index, decimals: 2)))
    }

    // MARK: Índice do corpo caloso

    static func callosalIndex(in viewer: IsiXViewer, lines given: [MeasuredLine]? = nil) throws -> MeasureOutcome {
        let all = try given ?? lines(in: viewer)
        let selected = all.filter(\.roi.isSelected)
        let chosen = selected.count == 4 ? selected : all
        let result = try NeuroMeasures.callosalIndex(chosen.map(\.segment))
        let longest = chosen.max { $0.segment.lengthMM < $1.segment.lengthMM }
        for line in chosen {
            rename(line.roi, to: line.roi.id == longest?.roi.id ? "Corpo caloso (AP)" : "Espessura", in: viewer)
        }
        return MeasureOutcome(title: "Índice do corpo caloso", text: result.summary,
                              entry: ReportEntry(kind: .callosal, sentence: result.summary, styled: ClinicPhrases.callosal(result),
                                                 value: Fmt.number(result.index, decimals: 2)))
    }

    // MARK: Desvio da linha média

    /// Uma linha sobre a linha média ideal e um ponto no septo pelúcido. Sem
    /// ponto, vale uma segunda linha: a mais longa é a linha média, e o septo é
    /// a ponta da outra que fica mais longe dela.
    static func midlineShift(in viewer: IsiXViewer, lines given: [MeasuredLine]? = nil,
                             marks givenMarks: [(roi: IsiXROI, point: Vec3)]? = nil) throws -> MeasureOutcome {
        let all = try given ?? lines(in: viewer)
        let marks = try givenMarks ?? points(in: viewer)
        guard let longest = all.max(by: { $0.segment.lengthMM < $1.segment.lengthMM }) else {
            throw MeasureError.needsLineAndPoint
        }
        let septum: Vec3
        if marks.count == 1 {
            septum = marks[0].point
            rename(marks[0].roi, to: "Septo pelúcido", in: viewer)
        } else if marks.isEmpty, all.count == 2, let other = all.first(where: { $0.roi.id != longest.roi.id }) {
            let d1 = Geometry.pointToLine(other.segment.start, through: longest.segment.start, and: longest.segment.end)?.distance ?? 0
            let d2 = Geometry.pointToLine(other.segment.end, through: longest.segment.start, and: longest.segment.end)?.distance ?? 0
            septum = d1 >= d2 ? other.segment.start : other.segment.end
            rename(other.roi, to: "Septo pelúcido", in: viewer)
        } else {
            throw MeasureError.needsLineAndPoint
        }
        rename(longest.roi, to: "Linha média", in: viewer)
        let result = try NeuroMeasures.midlineShift(midline: longest.segment, septum: septum)
        return MeasureOutcome(title: "Desvio da linha média", text: result.summary,
                              entry: ReportEntry(kind: .midline, sentence: result.summary, styled: ClinicPhrases.midline(result),
                                                 value: ClinicPhrases.midlineValue(result)))
    }

    // MARK: Volume de hematoma (A × B × C × 0,52)

    /// As janelas cujas linhas valem para o exame da frente: ela mesma e as outras do mesmo exame.
    static func viewersOfSameStudy(as front: IsiXViewer, among open: [IsiXViewer]) -> [IsiXViewer] {
        guard let study = ReportCommands.study(of: front) else { return [front] }
        return [front] + open.filter { $0.id != front.id && ReportCommands.study(of: $0) == study }
    }

    /// Uma linha candidata a eixo do hematoma, de um corte de uma série ou de um plano de uma janela de MPR.
    struct HematomaLine {
        var line: MeasuredLine
        /// A janela da série; `nil` no MPR, onde o IsiX não deixa mudar o nome da linha.
        var viewer: IsiXViewer?
        /// A janela e o corte (ou o plano) em que a linha está.
        var window: UUID
        var cut: String
    }

    /// As linhas dos planos à mostra nas janelas de reconstrução (MPR) abertas a partir destas séries.
    static func reconstructionLines(in windows: [IsiXMPRWindow], from viewers: [IsiXViewer]) -> (lines: [HematomaLine], report: [String]) {
        var found: [HematomaLine] = []
        var report: [String] = []
        for window in windows {
            guard let snapshot = try? window.snapshot(), viewers.contains(where: { $0.id == snapshot.source }) else { continue }
            var count = 0
            for plane in snapshot.planes where plane.isInteractive {
                for roi in plane.measurements where !otherMeasureNames.contains(roi.name) {
                    guard let line = measured(roi, geometry: plane.geometry) else { continue }
                    count += 1
                    found.append(HematomaLine(line: line, viewer: nil, window: window.id, cut: "plano \(plane.index)"))
                }
            }
            report.append("janela de reconstrução (MPR): \(count)")
        }
        return (found, report)
    }

    /// Os nomes que os outros comandos dão às suas linhas: não são eixos de hematoma.
    static let otherMeasureNames: Set<String> = ["Cornos frontais", "Crânio (interno)", "Corpo caloso (AP)", "Espessura",
                                                 "Linha média", "Septo pelúcido"]

    /// As três linhas do hematoma, na ordem A, B, C: A e B são as do mesmo corte, e C a do outro.
    ///
    /// Valem, na ordem: as três selecionadas, as três únicas à mostra (cortes atuais e planos do MPR), as três únicas
    /// do MPR, as três únicas de tudo o que está aberto. A
    /// procura vai além do corte atual porque, numa janela dividida em quadros, o IsiX só informa o do quadro selecionado.
    static func hematomaLines(in viewers: [IsiXViewer], reconstructions: [IsiXMPRWindow] = []) throws -> [HematomaLine] {
        var all: [HematomaLine] = []
        var current: [HematomaLine] = []
        var report: [String] = []
        for viewer in viewers {
            // Uma janela que não dá para ler não impede a medida, mas aparece na explicação.
            guard let series = try? viewer.series() else {
                report.append("uma janela que não consegui ler")
                continue
            }
            var count = 0
            for slice in 0..<series.sliceCount {
                for line in (try? lines(in: viewer, slice: slice)) ?? [] where !otherMeasureNames.contains(line.roi.name) {
                    count += 1
                    let item = HematomaLine(line: line, viewer: viewer, window: viewer.id.rawValue, cut: "\(line.roi.phase)/\(slice)")
                    // A mesma série aberta em duas janelas mostra a mesma linha duas vezes: conta uma só.
                    if let twin = all.firstIndex(where: { $0.window != item.window && isSame($0, item) }) {
                        if line.roi.isSelected, !all[twin].line.roi.isSelected { all[twin] = item }
                    } else {
                        all.append(item)
                    }
                    if slice == series.currentSlice, !current.contains(where: { isSame($0, item) }) { current.append(item) }
                }
            }
            report.append("«\(series.seriesDescription ?? "série sem nome")»: \(count)")
        }
        let mpr = reconstructionLines(in: reconstructions, from: viewers)
        report += mpr.report
        // O MPR pode mostrar uma linha que já está na série de origem: vale a da série, que aceita o nome.
        all += mpr.lines.filter { item in !all.contains { isSame($0, item) } }
        current += mpr.lines.filter { item in !current.contains { isSame($0, item) } }
        let selected = all.filter { $0.line.roi.isSelected }
        guard let chosen = [selected, current, mpr.lines, all].first(where: { $0.count == 3 }) else {
            throw MeasureError.needsThreeLines(found: all.count, windows: report)
        }
        let longestFirst = chosen.sorted { $0.line.segment.lengthMM > $1.line.segment.lengthMM }
        func sameSlice(_ x: HematomaLine, _ y: HematomaLine) -> Bool {
            x.window == y.window && x.cut == y.cut
        }
        for item in longestFirst {
            let together = longestFirst.filter { sameSlice($0, item) }
            if together.count == 2 { return together + longestFirst.filter { !sameSlice($0, item) } }
        }
        return longestFirst
    }

    static func isSame(_ a: HematomaLine, _ b: HematomaLine) -> Bool {
        a.line.roi.id == b.line.roi.id || sameLine(a.line.segment, b.line.segment)
    }

    private static func sameLine(_ a: Segment, _ b: Segment) -> Bool {
        func near(_ p: Vec3, _ q: Vec3) -> Bool { (p - q).length < 0.1 }
        return (near(a.start, b.start) && near(a.end, b.end)) || (near(a.start, b.end) && near(a.end, b.start))
    }

    static func hematoma(in viewers: [IsiXViewer], reconstructions: [IsiXMPRWindow] = []) throws -> MeasureOutcome {
        let axes = try hematomaLines(in: viewers, reconstructions: reconstructions)
        let result = try NeuroMeasures.hematoma(a: axes[0].line.segment, b: axes[1].line.segment, c: axes[2].line.segment)
        for (item, name) in zip(axes, ["Hematoma A", "Hematoma B", "Hematoma C"]) {
            if let viewer = item.viewer { rename(item.line.roi, to: name, in: viewer) }
        }
        return MeasureOutcome(title: "Volume de hematoma", text: result.summary,
                              entry: ReportEntry(kind: .hematoma, sentence: result.sentence, warning: result.warning,
                                                 styled: ClinicPhrases.hematoma(result), value: result.measures))
    }
}
