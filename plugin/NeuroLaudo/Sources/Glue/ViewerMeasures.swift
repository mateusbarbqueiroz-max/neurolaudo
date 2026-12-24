//  NeuroLaudo — lê as medidas que o usuário desenhou no visualizador e entrega
//  ao núcleo de cálculo. Sem interface: o resultado é texto, mostrado por quem chama.

import Foundation
import IsiXPluginKit

/// O resultado de um comando, pronto para mostrar e para colar no laudo.
struct MeasureOutcome: Equatable, Sendable {
    var title: String
    var text: String
    /// O que o botão Copiar copia; `nil`: o texto inteiro; vazio: sem botão Copiar.
    var copyText: String? = nil
    /// A frase que entra no texto para o laudo do exame, se o comando mediu algo.
    var entry: ReportEntry? = nil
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
    /// As linhas de medida do corte atual.
    static func lines(in viewer: IsiXViewer) throws -> [MeasuredLine] {
        let geometry = try viewer.geometry()
        return try viewer.rois().compactMap { roi in
            guard roi.kind == .line else { return nil }
            let ends = endpoints(of: roi, geometry: geometry)
            guard ends.count >= 2, let first = ends.first, let last = ends.last else { return nil }
            return MeasuredLine(roi: roi, segment: Segment(start: first, end: last))
        }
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
    /// selecionadas; senão, as duas únicas do corte.
    static func twoLines(in viewer: IsiXViewer) throws -> (MeasuredLine, MeasuredLine) {
        let all = try lines(in: viewer)
        let selected = all.filter(\.roi.isSelected)
        if selected.count == 2 { return (selected[0], selected[1]) }
        guard all.count == 2 else { throw MeasureError.needsTwoLines(found: all.count) }
        return (all[0], all[1])
    }

    private static func rename(_ roi: IsiXROI, to name: String, in viewer: IsiXViewer) {
        // Rotular a medida na imagem é um extra: se falhar, o resultado continua valendo.
        _ = try? viewer.updateROI(roi.id, IsiXROIUpdate(name: name))
    }

    // MARK: Índice de Evans

    static func evans(in viewer: IsiXViewer) throws -> MeasureOutcome {
        let (a, b) = try twoLines(in: viewer)
        let result = try NeuroMeasures.evans(a.segment, b.segment)
        let horns = a.segment.lengthMM <= b.segment.lengthMM ? a : b
        let skull = a.segment.lengthMM <= b.segment.lengthMM ? b : a
        rename(horns.roi, to: "Cornos frontais", in: viewer)
        rename(skull.roi, to: "Crânio (interno)", in: viewer)
        return MeasureOutcome(title: "Índice de Evans", text: result.summary,
                              entry: ReportEntry(kind: .evans, sentence: result.summary, styled: ClinicPhrases.evans(result)))
    }

    // MARK: Índice do corpo caloso

    static func callosalIndex(in viewer: IsiXViewer) throws -> MeasureOutcome {
        let all = try lines(in: viewer)
        let selected = all.filter(\.roi.isSelected)
        let chosen = selected.count == 4 ? selected : all
        let result = try NeuroMeasures.callosalIndex(chosen.map(\.segment))
        let longest = chosen.max { $0.segment.lengthMM < $1.segment.lengthMM }
        for line in chosen {
            rename(line.roi, to: line.roi.id == longest?.roi.id ? "Corpo caloso (AP)" : "Espessura", in: viewer)
        }
        return MeasureOutcome(title: "Índice do corpo caloso", text: result.summary,
                              entry: ReportEntry(kind: .callosal, sentence: result.summary, styled: ClinicPhrases.callosal(result)))
    }

    // MARK: Desvio da linha média

    /// Uma linha sobre a linha média ideal e um ponto no septo pelúcido. Sem
    /// ponto, vale uma segunda linha: a mais longa é a linha média, e o septo é
    /// a ponta da outra que fica mais longe dela.
    static func midlineShift(in viewer: IsiXViewer) throws -> MeasureOutcome {
        let all = try lines(in: viewer)
        let marks = try points(in: viewer)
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
                              entry: ReportEntry(kind: .midline, sentence: result.summary, styled: ClinicPhrases.midline(result)))
    }

    // MARK: Volume de hematoma (A × B × C × 0,52)

    /// As janelas cujas linhas valem para o exame da frente: ela mesma e as outras do mesmo exame.
    static func viewersOfSameStudy(as front: IsiXViewer, among open: [IsiXViewer]) -> [IsiXViewer] {
        guard let study = ReportCommands.study(of: front) else { return [front] }
        return [front] + open.filter { $0.id != front.id && ReportCommands.study(of: $0) == study }
    }

    /// As três linhas do hematoma nos cortes que estão na tela, na ordem A, B, C. Valem as três selecionadas, se houver
    /// exatamente três; senão, as três únicas. A e B são as do mesmo corte, e C a do outro plano.
    static func hematomaLines(in viewers: [IsiXViewer]) throws -> [(line: MeasuredLine, viewer: IsiXViewer)] {
        var all: [(line: MeasuredLine, viewer: IsiXViewer)] = []
        for (index, viewer) in viewers.enumerated() {
            // Uma outra janela que não dá para ler (por exemplo, sem posição na imagem) não impede a medida.
            let found = index == 0 ? try lines(in: viewer) : (try? lines(in: viewer)) ?? []
            for line in found {
                // A mesma série aberta em duas janelas mostra a mesma linha duas vezes: conta uma só.
                if let twin = all.firstIndex(where: { $0.viewer.id != viewer.id && sameLine($0.line.segment, line.segment) }) {
                    if line.roi.isSelected, !all[twin].line.roi.isSelected { all[twin] = (line, viewer) }
                } else {
                    all.append((line, viewer))
                }
            }
        }
        let selected = all.filter { $0.line.roi.isSelected }
        let chosen = selected.count == 3 ? selected : all
        guard chosen.count == 3 else { throw MeasureError.needsThreeLines(found: all.count) }
        let longestFirst = chosen.sorted { $0.line.segment.lengthMM > $1.line.segment.lengthMM }
        for item in longestFirst {
            let sameSlice = longestFirst.filter { $0.viewer.id == item.viewer.id }
            if sameSlice.count == 2 { return sameSlice + longestFirst.filter { $0.viewer.id != item.viewer.id } }
        }
        return longestFirst
    }

    private static func sameLine(_ a: Segment, _ b: Segment) -> Bool {
        func near(_ p: Vec3, _ q: Vec3) -> Bool { (p - q).length < 0.1 }
        return (near(a.start, b.start) && near(a.end, b.end)) || (near(a.start, b.end) && near(a.end, b.start))
    }

    static func hematoma(in viewers: [IsiXViewer]) throws -> MeasureOutcome {
        let axes = try hematomaLines(in: viewers)
        let result = try NeuroMeasures.hematoma(a: axes[0].line.segment, b: axes[1].line.segment, c: axes[2].line.segment)
        for (item, name) in zip(axes, ["Hematoma A", "Hematoma B", "Hematoma C"]) { rename(item.line.roi, to: name, in: item.viewer) }
        return MeasureOutcome(title: "Volume de hematoma", text: result.summary,
                              entry: ReportEntry(kind: .hematoma, sentence: result.sentence, warning: result.warning,
                                                 styled: ClinicPhrases.hematoma(result)))
    }
}
