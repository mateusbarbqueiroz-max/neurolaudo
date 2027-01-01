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
    /// As linhas já tinham nome: foram medidas antes, talvez em outro dia.
    var isKnownMark = false
    /// Falso para o que chega sem ninguém ter pedido agora: a janela aparece, e as teclas continuam onde estavam.
    var takesKeys = true
    /// O aviso não some sozinho: fica até outro tomar o lugar dele ou `hideNotice`.
    var stays = false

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

    /// Este resultado, no lugar do de uma medida que o usuário apagou da imagem.
    func replacing(_ old: ReportEntry?) -> MeasureOutcome {
        guard let value = old?.value else { return self }
        var new = self
        new.text += "\nNo lugar da medida apagada: \(value)."
        return new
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
    /// A perpendicular à imagem em que a linha está.
    var normal: Vec3
    /// A imagem diz onde está no paciente? Uma captura de tela não diz, e o IsiX põe o zero no canto dela.
    var isPlaced = true

    var axis: LesionResult.Axis { (segment, normal) }
}

/// Um ângulo desenhado com uma ferramenta do IsiX: Ângulo (três pontos, com o vértice no meio) ou Ângulo de Cobb (duas linhas).
struct MeasuredAngle: Sendable {
    var roi: IsiXROI
    var first: Segment
    var second: Segment
    var isTwoLines: Bool
}

extension IsiXImageGeometry {
    /// A perpendicular à imagem, com comprimento 1.
    var normal: Vec3 {
        let cross = Vec3(rowDirection).cross(Vec3(columnDirection))
        return cross.length > 1e-9 ? cross * (1 / cross.length) : Vec3(x: 0, y: 0, z: 1)
    }

    /// O centro da imagem, no paciente.
    var center: Vec3 { Vec3(patientPoint(of: IsiXPixelPoint(x: Double(columns) / 2, y: Double(rows) / 2))) }
    var isPlaced: Bool { imagePosition.x != 0 || imagePosition.y != 0 || imagePosition.z != 0 }
}

/// O que está desenhado em uma imagem: um corte de uma série ou um plano de uma janela de reconstrução (MPR).
struct Drawing {
    /// A janela da série; `nil` no MPR, onde o IsiX não deixa mudar o nome das marcas.
    var viewer: IsiXViewer?
    var window: UUID
    var cut: String
    var geometry: IsiXImageGeometry
    var lines: [MeasuredLine]
    var points: [(roi: IsiXROI, point: Vec3)]
    var angles: [MeasuredAngle]
    /// Os ângulos em que faltou um clique.
    var unfinished: [IsiXROI] = []
    /// As áreas: oval, retângulo, polígono ou pincel.
    var areas: [IsiXROI] = []

    var isEmpty: Bool { lines.isEmpty && points.isEmpty && angles.isEmpty }
    var plane: ImagePlane? { ImagePlane.of(row: Vec3(geometry.rowDirection), column: Vec3(geometry.columnDirection)) }
    /// Quanto o plano está inclinado em relação ao coronal da mesa, em graus.
    var tiltFromCoronal: Double { acos(min(1, abs(geometry.normal.y))) * 180 / .pi }
}

@MainActor enum ViewerMeasures {
    // MARK: o que está desenhado

    /// No corte à mostra de uma janela, ou no corte `slice`.
    static func drawing(in viewer: IsiXViewer, slice: Int? = nil) throws -> Drawing {
        let rois = try viewer.rois(slice: slice)
        let cut = rois.first.map { "\($0.phase)/\($0.slice)" } ?? ""
        return drawing(rois, geometry: try viewer.geometry(slice: slice), viewer: viewer, window: viewer.id.rawValue, cut: cut)
    }

    /// Nos planos à mostra das janelas de MPR abertas a partir destas séries.
    static func drawings(in windows: [IsiXMPRWindow], from viewers: [IsiXViewer]) -> [Drawing] {
        windows.flatMap { window -> [Drawing] in
            guard let snapshot = try? window.snapshot(), viewers.contains(where: { $0.id == snapshot.source }) else { return [] }
            return snapshot.planes.filter(\.isInteractive).map {
                drawing($0.measurements.map(named), geometry: $0.geometry, viewer: nil, window: window.id, cut: "plano \($0.index)")
            }
        }
    }

    private static func drawing(_ rois: [IsiXROI], geometry: IsiXImageGeometry, viewer: IsiXViewer?, window: UUID, cut: String) -> Drawing {
        Drawing(viewer: viewer, window: window, cut: cut, geometry: geometry, lines: rois.compactMap { measured($0, geometry: geometry) },
                points: rois.compactMap { roi in roi.kind == .point ? endpoints(of: roi, geometry: geometry).first.map { (roi, $0) } : nil },
                angles: rois.compactMap { angle($0, geometry: geometry) },
                unfinished: rois.filter { ($0.kind == .angle && $0.points.count < 3) || (isCobbTool($0) && $0.points.count < 4) },
                areas: rois.filter { [.oval, .rectangle, .polygon, .brush].contains($0.kind) })
    }

    /// No MPR o IsiX não deixa mudar o nome das marcas: o complemento lembra o nome que deu a cada uma, para não medir a mesma duas vezes.
    private static var reconstructionNames: [IsiXROIID: String] = [:]

    private static func named(_ roi: IsiXROI) -> IsiXROI {
        guard let name = reconstructionNames[roi.id] else { return roi }
        var known = roi
        known.name = name
        return known
    }

    private static func angle(_ roi: IsiXROI, geometry: IsiXImageGeometry) -> MeasuredAngle? {
        let isTwoLines = isCobbTool(roi)
        guard roi.kind == .angle || isTwoLines else { return nil }
        let p = endpoints(of: roi, geometry: geometry)
        if isTwoLines, p.count == 4 {
            return MeasuredAngle(roi: roi, first: Segment(start: p[0], end: p[1]), second: Segment(start: p[2], end: p[3]), isTwoLines: true)
        }
        guard !isTwoLines, p.count == 3 else { return nil } // Com menos pontos, falta um clique (`unfinished`).
        return MeasuredAngle(roi: roi, first: Segment(start: p[1], end: p[0]), second: Segment(start: p[1], end: p[2]), isTwoLines: false)
    }

    /// O IsiX não diz qual é a ferramenta, e outras também fazem marcas de quatro pontos: vale o nome que ele dá à marca ("Cobb" em
    /// todas as línguas) ou o que o complemento já deu.
    private static func isCobbTool(_ roi: IsiXROI) -> Bool {
        roi.kind == .other && (roi.name.range(of: "cobb", options: .caseInsensitive) != nil || MeasureCommand.isAngleName(roi.name))
    }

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
        return MeasuredLine(roi: roi, segment: Segment(start: first, end: last), normal: geometry.normal, isPlaced: geometry.isPlaced)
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
    /// selecionadas; senão, as duas únicas do corte.
    static func twoLines(in viewer: IsiXViewer) throws -> (MeasuredLine, MeasuredLine) { try two(of: lines(in: viewer), names: []) }

    private static func two(of all: [MeasuredLine], names: Set<String>) throws -> (MeasuredLine, MeasuredLine) {
        let two = chosen(2, of: all, names: names)
        guard two.count == 2 else { throw MeasureError.needsTwoLines(found: all.count) }
        return (two[0], two[1])
    }

    /// As linhas de uma medida que pede `count` delas: as selecionadas, as que ainda não têm nome de medida, as que já têm o desta
    /// (`names`) ou todas, o primeiro grupo que tiver esse número. Assim, outra medida no mesmo corte não atrapalha.
    private static func chosen(_ count: Int, of all: [MeasuredLine], names: Set<String>) -> [MeasuredLine] {
        [all.filter(\.roi.isSelected), all.filter { !MeasureCommand.isLabelled($0.roi.name) }, all.filter { names.contains($0.roi.name) }]
            .first { $0.count == count } ?? all
    }

    /// Rotular a medida na imagem é um extra: se falhar, o resultado continua valendo.
    static func rename(_ roi: IsiXROI, to name: String, in viewer: IsiXViewer?) {
        guard let viewer else { return reconstructionNames[roi.id] = name }
        _ = try? viewer.updateROI(roi.id, IsiXROIUpdate(name: name))
    }

    // MARK: Índice de Evans

    static func evans(_ all: [MeasuredLine], in viewer: IsiXViewer?) throws -> MeasureOutcome {
        let (a, b) = try two(of: all, names: evansNames)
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

    static func callosalIndex(_ all: [MeasuredLine], in viewer: IsiXViewer?) throws -> MeasureOutcome {
        let chosen = chosen(4, of: all, names: callosalNames)
        let result = try NeuroMeasures.callosalIndex(chosen.map(\.segment))
        let longest = chosen.max { $0.segment.lengthMM < $1.segment.lengthMM }
        for line in chosen {
            rename(line.roi, to: line.roi.id == longest?.roi.id ? "Corpo caloso (AP)" : "Espessura", in: viewer)
        }
        return MeasureOutcome(title: "Índice do corpo caloso", text: result.summary,
                              entry: ReportEntry(kind: .callosal, sentence: result.summary, styled: ClinicPhrases.callosal(result),
                                                 value: Fmt.number(result.index, decimals: 2)))
    }

    /// A linha de referência de uma distância e a marca do outro extremo: um ponto ou, sem ele, uma segunda linha, de que vale a ponta
    /// mais longe da primeira. Entre todas as do corte, as linhas de outra medida só valem se não houver mais nada; com `isChosen`, são já as
    /// desta. Um ponto novo vale mais que o antigo.
    private static func lineAndTip(_ lines: [MeasuredLine], _ marks: [(roi: IsiXROI, point: Vec3)], names: Set<String>, isChosen: Bool)
        -> (line: MeasuredLine, tip: (roi: IsiXROI, point: Vec3))? {
        let own = lines.filter { isChosen || !MeasureCommand.isLabelled($0.roi.name) || names.contains($0.roi.name) }
        let fresh = marks.filter { !MeasureCommand.isLabelled($0.roi.name) }
        let all = own.isEmpty ? lines : own, points = fresh.isEmpty ? marks : fresh
        guard let longest = all.max(by: { $0.segment.lengthMM < $1.segment.lengthMM }) else { return nil }
        if points.count == 1 { return (longest, points[0]) }
        guard points.isEmpty, all.count == 2, let other = all.first(where: { $0.roi.id != longest.roi.id }) else { return nil }
        func distance(_ point: Vec3) -> Double { Geometry.pointToLine(point, through: longest.segment.start, and: longest.segment.end)?.distance ?? 0 }
        let ends = other.segment
        return (longest, (other.roi, distance(ends.start) >= distance(ends.end) ? ends.start : ends.end))
    }

    // MARK: Desvio da linha média

    /// Uma linha sobre a linha média ideal e um ponto no septo pelúcido (ou uma segunda linha, que sai dele).
    static func midlineShift(_ lines: [MeasuredLine], marks: [(roi: IsiXROI, point: Vec3)], isChosen: Bool = false,
                             in viewer: IsiXViewer?) throws -> MeasureOutcome {
        guard let (midline, septum) = lineAndTip(lines, marks, names: midlineNames, isChosen: isChosen) else { throw MeasureError.needsLineAndPoint }
        rename(midline.roi, to: "Linha média", in: viewer)
        rename(septum.roi, to: "Septo pelúcido", in: viewer)
        let result = try NeuroMeasures.midlineShift(midline: midline.segment, septum: septum.point)
        return MeasureOutcome(title: "Desvio da linha média", text: result.summary,
                              entry: ReportEntry(kind: .midline, sentence: result.summary, styled: ClinicPhrases.midline(result),
                                                 value: ClinicPhrases.midlineValue(result)))
    }

    // MARK: Tonsilas cerebelares

    static let tonsilNames: Set<String> = ["Linha de McRae", "Tonsila cerebelar"]

    /// A linha de McRae, do básion ao opístio, e um ponto na ponta da tonsila mais baixa (ou uma segunda linha, que sai dela).
    static func tonsils(_ lines: [MeasuredLine], marks: [(roi: IsiXROI, point: Vec3)], isChosen: Bool = false,
                        in viewer: IsiXViewer?) throws -> MeasureOutcome {
        guard let (line, tip) = lineAndTip(lines, marks, names: tonsilNames, isChosen: isChosen) else {
            throw PluginFailure("As tonsilas pedem a linha de McRae, do básion ao opístio, e um ponto na ponta da tonsila mais baixa, no sagital.")
        }
        let result = try NeuroMeasures.tonsils(mcRae: line.segment, tip: tip.point), styled = ClinicPhrases.tonsils(result)
        rename(line.roi, to: "Linha de McRae", in: viewer)
        rename(tip.roi, to: "Tonsila cerebelar", in: viewer)
        var text = styled[.sabin] ?? ""
        if result.isDescended { text += "\nReferência: até 3 mm, normal; de 3 a 5 mm, limítrofe; acima de 5 mm, patológico (Aboulezz et al., 1985)." }
        if let warning = result.warning { text += "\n" + warning }
        return MeasureOutcome(title: "Tonsilas cerebelares", text: text,
                              entry: ReportEntry(kind: .tonsils, sentence: styled[.sabin] ?? "", warning: result.warning, styled: styled,
                                                 value: result.value))
    }

    // MARK: Densidade, ADC ou sinal de uma área

    static let areaName = "Área medida", oppositeName = "Lado contralateral"
    /// Esta área já foi medida? O nome, posto na primeira vez, diz.
    static func isMeasured(_ area: IsiXROI) -> Bool { area.name == areaName || area.name == oppositeName }

    /// A média de uma área e, se `others` tem uma no mesmo lugar do outro lado, a comparação. Só copia: o complemento não sabe de que é a
    /// área. O nome guarda o papel de cada uma, porque o IsiX põe na frente da lista a marca em que se clica.
    static func area(_ chosen: IsiXROI, among others: [IsiXROI], geometry: IsiXImageGeometry, in viewer: IsiXViewer,
                     named name: String? = nil) throws -> MeasureOutcome {
        var pair = [chosen], best = Double.infinity
        let axis = others.count > 1 ? headAxis(of: viewer, geometry) : nil
        for other in others where other.id != chosen.id {
            guard let gap = mirrorGap(chosen, other, axis, geometry, in: viewer), gap < best else { continue }
            best = gap
            pair = isMeasured(other, before: chosen, in: others) ? [other, chosen] : [chosen, other]
        }
        let values = try pair.map { try viewer.statistics(of: $0.id) }, own = values[0]
        guard values.allSatisfy({ AreaResult.isReal(mean: $0.mean, deviation: $0.standardDeviation) }) else {
            throw PluginFailure("Esta área não tem pixels para medir: está pequena demais ou fora da cabeça. Apague-a e desenhe de novo.")
        }
        let result = AreaResult(quantity: try quantity(of: viewer, named: name), mean: own.mean, opposite: pair.count == 2 ? values[1].mean : nil)
        for (roi, name) in zip(pair, [areaName, oppositeName]) { rename(roi, to: name, in: viewer) }
        var text = result.summary.prefix(1).uppercased() + result.summary.dropFirst()
        var details = ""
        if case .density = result.quantity { details = "Desvio padrão: \(Int(own.standardDeviation.rounded())) UH. " }
        if let area = own.area, area > 0 { details += "Área: \(Fmt.number(area / 100, decimals: 1)) cm²." }
        if !details.isEmpty { text += "\n" + details.trimmingCharacters(in: .whitespaces) }
        return MeasureOutcome(title: result.title, text: text, copyText: result.fragment ?? "")
    }

    private static func quantity(of viewer: IsiXViewer, named name: String?) throws -> AreaResult.Quantity {
        let series = try viewer.series(), modality = series.modality?.uppercased() ?? ""
        let kind = SeriesClassifier.classify(description: name ?? series.seriesDescription ?? "", modality: modality)
        if kind == .perfusion { return .map }
        guard kind == .adc else { return modality == "CT" ? .density : .signal }
        // A unidade é a da série: em um corte só, com muito fundo, a mediana engana por dez vezes.
        let last = max(0, series.sliceCount - 1)
        let medians = Set([0.3, 0.4, 0.5, 0.6, 0.7].map { Int(Double(last) * $0) }).compactMap { medianSignal(of: viewer, slice: $0) }.sorted()
        return .adc(scale: medians.isEmpty ? nil : AreaResult.adcScale(median: medians[medians.count / 2]))
    }

    /// A mediana dos pixels com sinal, em uma amostra do corte.
    private static func medianSignal(of viewer: IsiXViewer, slice: Int) -> Double? {
        let samples = (try? viewer.image(slice: slice).scalarPixels?.samples) ?? []
        let values = stride(from: 0, to: samples.count, by: max(1, samples.count / 20_000)).map { samples[$0] }.filter { $0 > 0 }.sorted()
        return values.isEmpty ? nil : Double(values[values.count / 2])
    }

    /// Das duas, a da lesão é a que já tem esse nome ou, sem nome nosso, a primeira desenhada: a de número menor ("Oval 1") ou a que o
    /// IsiX põe depois na lista.
    private static func isMeasured(_ a: IsiXROI, before b: IsiXROI, in list: [IsiXROI]) -> Bool {
        func turn(_ roi: IsiXROI) -> Int {
            if roi.name == areaName { return 0 }
            if roi.name == oppositeName { return Int.max }
            let last = roi.name.split(separator: " ").last.map(String.init) ?? ""
            return Int(last) ?? Int.max - 1
        }
        let first = turn(a), second = turn(b)
        if first != second { return first < second }
        let one = list.firstIndex { $0.id == a.id } ?? 0, other = list.firstIndex { $0.id == b.id } ?? 0
        return one > other
    }

    /// O eixo de simetria da cabeça no corte à mostra, se de um lado ao outro da imagem é de um lado ao outro do paciente (não no sagital).
    private static func headAxis(of viewer: IsiXViewer, _ geometry: IsiXImageGeometry) -> HeadAxis? {
        guard abs(geometry.rowDirection.x) > 0.8, let pixels = try? viewer.image().scalarPixels else { return nil }
        let isCT = (try? viewer.series().modality)?.uppercased() == "CT"
        return HeadAxis.find(pixels.samples, width: pixels.width, columnMM: geometry.columnSpacing, rowMM: geometry.rowSpacing, isCT: isCT)
    }

    private static func mirrorGap(_ a: IsiXROI, _ b: IsiXROI, _ axis: HeadAxis?, _ geometry: IsiXImageGeometry, in viewer: IsiXViewer) -> Double? {
        func center(_ roi: IsiXROI) -> Vec3? {
            let ends = endpoints(of: roi, geometry: geometry)
            return ends.isEmpty ? nil : ends.reduce(Vec3(x: 0, y: 0, z: 0), +) * (1 / Double(ends.count))
        }
        guard let one = center(a), let other = center(b) else { return nil }
        func place(_ point: Vec3) -> HeadAxis.Place {
            let pixel = geometry.pixelPoint(of: IsiXVector3(x: point.x, y: point.y, z: point.z))
            return (pixel.x * geometry.columnSpacing, pixel.y * geometry.rowSpacing)
        }
        if let gap = axis?.gap(place(one), place(other)) { return gap }
        // Sem o eixo, ou se ele não serve (os ombros cortados pelo campo): o meio da cabeça na altura das duas ou, sem as bordas dela, o da imagem.
        let between = (one + other) * 0.5
        let row = geometry.pixelPoint(of: IsiXVector3(x: between.x, y: between.y, z: between.z)).y
        let pixels = try? viewer.image().scalarPixels, isCT = (try? viewer.series().modality)?.uppercased() == "CT"
        let column = pixels.flatMap { AreaResult.middleColumn($0.samples, width: $0.width, row: Int(row.rounded()), isCT: isCT) }
        let middle = geometry.patientPoint(of: IsiXPixelPoint(x: column ?? Double(geometry.columns) / 2, y: row))
        return AreaResult.mirrorGap(one, other, middle: middle.x)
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
        /// A janela da série; `nil` no MPR.
        var viewer: IsiXViewer?
        /// A janela e o corte (ou o plano) em que a linha está.
        var window: UUID
        var cut: String

        /// As duas estão na mesma imagem.
        func isBeside(_ other: HematomaLine) -> Bool { window == other.window && cut == other.cut }
    }

    /// As linhas dos planos à mostra nas janelas de reconstrução (MPR) abertas a partir destas séries.
    static func reconstructionLines(in windows: [IsiXMPRWindow], from viewers: [IsiXViewer]) -> (lines: [HematomaLine], report: [String]) {
        var found: [HematomaLine] = []
        var report: [String] = []
        for window in windows {
            guard let snapshot = try? window.snapshot(), viewers.contains(where: { $0.id == snapshot.source }) else { continue }
            var count = 0
            for plane in snapshot.planes where plane.isInteractive {
                for roi in plane.measurements.map(named) where !isOtherMeasure(roi.name) {
                    guard let line = measured(roi, geometry: plane.geometry) else { continue }
                    count += 1
                    found.append(HematomaLine(line: line, viewer: nil, window: window.id, cut: "plano \(plane.index)"))
                }
            }
            report.append("janela de reconstrução (MPR): \(count)")
        }
        return (found, report)
    }

    static let evansNames: Set<String> = ["Cornos frontais", "Crânio (interno)"]
    static let callosalNames: Set<String> = ["Corpo caloso (AP)", "Espessura"]
    static let midlineNames: Set<String> = ["Linha média", "Septo pelúcido"]

    /// O nome que outra medida deu às linhas dela, que não são eixos de hematoma.
    static func isOtherMeasure(_ name: String) -> Bool {
        evansNames.contains(name) || callosalNames.contains(name) || midlineNames.contains(name) || tonsilNames.contains(name)
            || name.hasPrefix(MeasureCommand.curvePrefix)
    }

    /// As três linhas do hematoma, na ordem A, B, C: A e B são as do mesmo corte, e C a do outro.
    ///
    /// Valem, na ordem: as três selecionadas, as três únicas à mostra (cortes atuais e planos do MPR), as três únicas
    /// do MPR, as três únicas de tudo o que está aberto e, com mais linhas à mostra, as três que passam umas pelas outras. A
    /// procura vai além do corte atual porque, numa janela dividida em quadros, o IsiX só informa o do quadro selecionado.
    /// `left`: quantas linhas ainda sem medida, à mostra, ficaram de fora.
    private static func hematomaLines(_ scene: MeasureCommand.Scene) throws -> (axes: [HematomaLine], left: Int) {
        var all: [HematomaLine] = []
        var current: [HematomaLine] = []
        var report: [String] = []
        for viewer in scene.viewers {
            // Uma janela que não dá para ler não impede a medida, mas aparece na explicação.
            guard let series = try? viewer.series() else {
                report.append("uma janela que não consegui ler")
                continue
            }
            var count = 0
            for slice in 0..<series.sliceCount {
                for line in (try? lines(in: viewer, slice: slice)) ?? [] where !isOtherMeasure(line.roi.name) {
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
            let title = scene.name(viewer)
            report.append("«\(title.isEmpty ? "série sem nome" : title)»: \(count)")
        }
        let mpr = reconstructionLines(in: scene.reconstructions, from: scene.viewers)
        report += mpr.report
        // O MPR pode mostrar uma linha que já está na série de origem: vale a da série, que aceita o nome.
        all += mpr.lines.filter { item in !all.contains { isSame($0, item) } }
        current += mpr.lines.filter { item in !current.contains { isSame($0, item) } }
        func taken(_ lines: [HematomaLine]) -> (axes: [HematomaLine], left: Int) {
            let left = current.filter { item in !MeasureCommand.isLabelled(item.line.roi.name) && !lines.contains { isSame($0, item) } }
            return (sameCutFirst(lines), left.count)
        }
        func trio(_ lines: [HematomaLine]) -> [HematomaLine]? { LesionResult.onlyAxes(in: lines.map(\.line.axis)).map { $0.map { lines[$0] } } }
        // Cada janela e cada plano guardam selecionada a última linha desenhada neles: só é uma escolha com duas na mesma imagem.
        let selected = all.filter { $0.line.roi.isSelected }
        if selected.count == 3, MeasureCommand.isChoice(selected) { return (sameCutFirst(selected), 0) }
        if selected.count == 3, trio(selected) != nil { return taken(selected) }
        // As três de um hematoma já medido valem enquanto duas estão à mostra e nada novo foi desenhado nesses cortes: a outra pode ter
        // saído da tela, e a linha de uma lesão ter entrado.
        let known = all.filter { MeasureCommand.hematomaNames.contains($0.line.roi.name) }
        let isSameOne = !current.contains { !MeasureCommand.isLabelled($0.line.roi.name) } && known.filter { item in current.contains { isSame($0, item) } }.count >= 2
        let groups = [isSameOne ? known : [], current, mpr.lines, all].filter { lines in
            // Linhas de medidas diferentes só se juntam se passam umas pelas outras.
            lines.count == 3 && (Set(lines.map(\.line.roi.name).map { MeasureCommand.isLabelled($0) ? family($0) : "" }).count == 1 || LesionResult.areOne(lines.map(\.line.axis)))
        }
        guard let chosen = groups.first(where: { LesionResult.areOne($0.map(\.line.axis)) }) ?? trio(current) ?? groups.first else {
            throw MeasureError.needsThreeLines(found: all.count, windows: report)
        }
        return taken(chosen)
    }

    /// A medida de uma marca com nome: "Hematoma" para as três dele.
    private static func family(_ name: String) -> String { MeasureCommand.hematomaNames.contains(name) ? "Hematoma" : name }

    /// Três diâmetros na ordem do laudo: os dois do mesmo corte, do maior ao menor, e o do outro plano.
    static func sameCutFirst(_ lines: [HematomaLine]) -> [HematomaLine] {
        let longestFirst = lines.sorted { $0.line.segment.lengthMM > $1.line.segment.lengthMM }
        for item in longestFirst {
            let together = longestFirst.filter { $0.isBeside(item) }
            if together.count == 2 { return together + longestFirst.filter { !$0.isBeside(item) } }
        }
        return longestFirst
    }

    static func isSame(_ a: HematomaLine, _ b: HematomaLine) -> Bool {
        a.line.roi.id == b.line.roi.id || isSameLine(a.line.segment, b.line.segment)
    }

    static func isSameLine(_ a: Segment, _ b: Segment) -> Bool {
        func near(_ p: Vec3, _ q: Vec3) -> Bool { (p - q).length < 0.1 }
        return (near(a.start, b.start) && near(a.end, b.end)) || (near(a.start, b.end) && near(a.end, b.start))
    }

    static func hematoma(_ scene: MeasureCommand.Scene) throws -> MeasureOutcome {
        let (axes, left) = try hematomaLines(scene)
        let result = try NeuroMeasures.hematoma(a: axes[0].line.segment, b: axes[1].line.segment, c: axes[2].line.segment)
        for (item, name) in zip(axes, ["Hematoma A", "Hematoma B", "Hematoma C"]) {
            rename(item.line.roi, to: name, in: item.viewer)
        }
        let far = LesionResult.areOne(axes.map(\.line.axis)) ? nil : "Atenção: uma das três linhas está longe das outras: confira se é do mesmo hematoma."
        let warning = [result.warning, far].compactMap { $0 }.joined(separator: "\n"), lines = axes.map(\.line.segment)
        let note = MeasureCommand.leftOut(left, "que não passa por este hematoma", "que não passam por este hematoma")
        return MeasureOutcome(title: "Volume de hematoma", text: [result.sentence, warning].filter { !$0.isEmpty }.joined(separator: " ") + note,
                              entry: ReportEntry(kind: .hematoma, sentence: result.sentence, warning: warning.isEmpty ? nil : warning,
                                                 styled: ClinicPhrases.hematoma(result), value: result.measures,
                                                 place: MeasurePlace(center: Geometry.center(lines), reach: LesionResult.reach(lines),
                                                                     series: nil, normal: axes[0].line.normal)))
    }
}
