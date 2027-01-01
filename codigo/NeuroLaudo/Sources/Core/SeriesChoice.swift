//  NeuroLaudo — que série ocupa cada posição do protocolo e em que partes um exame de coluna se divide.
//  As regras foram acertadas em exames reais, públicos e anônimos, do acervo Imaging Data Commons.

import Foundation

extension NeuroProtocols {
    /// As séries que abrem primeiro: as da primeira parte do exame.
    static func select(_ proto: NeuroProtocol, from series: [SeriesInfo]) -> ProtocolSelection { parts(proto, from: series)[0] }

    /// As partes de um exame de coluna: cada bloco de cortes axiais com as séries que mostram o mesmo trecho, de cima para baixo. Os outros
    /// exames, e aqueles em que não se sabe o que cada série cobre, são uma parte só. O que falta (`missing`) falta no exame inteiro.
    static func parts(_ proto: NeuroProtocol, from series: [SeriesInfo]) -> [ProtocolSelection] {
        let usable = series.filter { $0.modality.uppercased() == proto.modality && $0.imageCount > 0 && !belongsElsewhere($0, proto) }
        let found = proto.region == .spine ? stretches(proto, usable) : []
        // Uma série de altura desconhecida só entra na primeira parte; num exame de uma parte só, entra qualquer uma.
        var parts = found.isEmpty ? [choose(proto, usable, nil)] : found.indices.map { index in
            choose(proto, usable, found[index]) { found.count == 1 || found[index].shows($0, in: $1) ?? (index == 0) }
        }
        let opened = Set(parts.flatMap(\.labels))
        let missing = proto.slots.filter { !$0.isOptional && !opened.contains($0.label) }.map(\.label)
        for index in parts.indices { parts[index].missing = missing }
        return parts
    }

    /// Para cada posição do protocolo, a melhor série ainda não usada para ver este trecho.
    private static func choose(_ proto: NeuroProtocol, _ series: [SeriesInfo], _ stretch: Stretch?,
                               where fits: (SeriesInfo, ProtocolSlot) -> Bool = { _, _ in true }) -> ProtocolSelection {
        var remaining = series
        var chosen = ProtocolSelection(series: [], missing: [])
        for slot in proto.slots {
            let ranked = remaining.compactMap { one -> (series: SeriesInfo, rank: [Int])? in
                guard let kind = slot.kindIndex(of: one), fits(one, slot) else { return nil }
                return (one, rank(one, kindIndex: kind, slot: slot, proto: proto, stretch: stretch))
            }
            guard let best = ranked.max(by: { $0.rank.lexicographicallyPrecedes($1.rank) })?.series else { continue }
            let last = remaining.filter { isRepeat($0, of: best) }.max { ($0.seriesNumber ?? 0) < ($1.seriesNumber ?? 0) } ?? best
            remaining.removeAll { $0.uid == last.uid }
            chosen.series.append(last)
            chosen.labels.append(slot.label)
        }
        return chosen
    }

    // MARK: entre séries do mesmo tipo

    /// Pontuação de uma série para ocupar uma posição: maior é melhor.
    private static func rank(_ s: SeriesInfo, kindIndex: Int, slot: ProtocolSlot, proto: NeuroProtocol, stretch: Stretch?) -> [Int] {
        func score(_ condition: Bool) -> Int { condition ? 1 : 0 }
        let isRightPlane = score(s.plane == (slot.plane ?? .axial)), region = StudyRegion.found(in: s.description).first
        // O pulmão de uma TC de pescoço e tórax fica por último.
        let isElsewhere = region == nil && !StudyRegion.elsewhere(in: s.description).isEmpty
        let isCounting = SeriesClassifier.isCounting(s.description)
        let isPlain = SeriesClassifier.classify(s) != .t1 || !SeriesClassifier.isFatSuppressed(s.description)
        // O plano pedido (ou o axial, se a posição não pede plano); quanto do trecho a série mostra; o tipo preferido.
        let order = slot.plane == nil ? [-kindIndex, isRightPlane, score(!isCounting)]
            : [isRightPlane, score(!isCounting), stretch?.share(of: s) ?? 0, -kindIndex]
        // A espessura de leitura, onde importa; o T1 sem supressão; mais imagens; o número de série menor.
        return [score(!isElsewhere)] + order + [score(slot.prefersThick && isThick(s)), score(isPlain), score(proto.modality == "CT" && region == proto.region),
                                                min(s.imageCount, 10_000), -(s.seriesNumber ?? 0)]
    }

    /// Corte grosso, de leitura. Sem a espessura no cabeçalho, julga pelo número de imagens. A sequência 3D serve para reconstruir, mesmo
    /// gravada em cortes de 2 mm.
    private static func isThick(_ s: SeriesInfo) -> Bool {
        let isMR = s.modality.uppercased() == "MR"
        if isMR, s.header?.isVolumetric == true { return false }
        return s.header?.sliceThicknessMM.map { $0 >= (isMR ? 2 : 2.5) } ?? (s.imageCount <= 80)
    }

    /// A mesma sequência feita de novo, inteira: em geral porque a primeira saiu mexida. O T1 não entra: o segundo pode ser o de depois do
    /// contraste. Na TC, duas séries de mesmo nome costumam ser duas fases.
    private static func isRepeat(_ s: SeriesInfo, of first: SeriesInfo) -> Bool {
        let kind = SeriesClassifier.classify(first)
        guard [.t2, .stir, .flair, .t2Star, .cisternography].contains(kind), s.uid != first.uid, SeriesClassifier.classify(s) == kind, s.plane == first.plane,
              s.imageCount == first.imageCount, s.header?.sliceThicknessMM == first.header?.sliceThicknessMM,
              SeriesClassifier.normalize(s.description) == SeriesClassifier.normalize(first.description) else { return false }
        guard let mine = s.coverage, let its = first.coverage else { return s.coverage == nil && first.coverage == nil }
        return s.header?.frameOfReference == first.header?.frameOfReference && mine.shared(with: its) >= 0.8 * max(mine.length, its.length)
    }

    /// Num exame de duas regiões, a série que se diz de outra delas.
    private static func belongsElsewhere(_ s: SeriesInfo, _ proto: NeuroProtocol) -> Bool {
        guard !proto.otherRegions.isEmpty else { return false }
        return StudyRegion.said(by: s).map { $0 != proto.region && proto.otherRegions.contains($0) } ?? false
    }

    // MARK: partes

    /// Um trecho da coluna que uma parte do exame mostra.
    private struct Stretch {
        var range: ClosedRange<Double>
        /// O referencial das coordenadas: entre dois diferentes, as alturas não se comparam.
        var frame: String?
        /// Feito de um bloco de cortes axiais ou, onde não há nenhum, de uma série sagital.
        var isAxial: Bool
        /// O bloco axial é do tipo que se lê primeiro (o T2).
        var isMain = false
        var seriesNumber: Int
        /// As séries axiais que deram origem a outras partes.
        var others: Set<String> = []

        init?(_ s: SeriesInfo) {
            guard let range = s.coverage else { return nil }
            (self.range, frame, isAxial, seriesNumber) = (range, s.header?.frameOfReference, s.plane == .axial, s.seriesNumber ?? .max)
        }

        var center: Double { (range.lowerBound + range.upperBound) / 2 }

        func canCompare(_ s: SeriesInfo) -> Bool { frame == nil || s.header?.frameOfReference == nil || s.header?.frameOfReference == frame }

        /// A série mostra este trecho, isto é, metade do mais curto dos dois está no outro? O sagital que faz falta e só mostra um pedaço
        /// do bloco ainda é melhor que nenhum. `nil` se não há como comparar.
        func shows(_ s: SeriesInfo, in slot: ProtocolSlot? = nil) -> Bool? {
            guard !others.contains(s.uid) else { return false }
            guard let its = s.coverage, canCompare(s) else { return nil }
            let isNeeded = slot.map { !$0.isOptional && $0.plane != .axial } ?? false
            return range.isSame(as: its, half: isAxial && isNeeded ? 0.25 : 0.5)
        }

        /// Quanto do trecho a série mostra, em quartos.
        func share(of s: SeriesInfo) -> Int {
            guard let its = s.coverage, canCompare(s) else { return 0 }
            return range.length > 0 ? Int((4 * range.shared(with: its) / range.length).rounded()) : range.isSame(as: its, half: 0.5) ? 4 : 0
        }
    }

    /// Os trechos em que o exame se divide, na ordem de leitura.
    private static func stretches(_ proto: NeuroProtocol, _ series: [SeriesInfo]) -> [Stretch] {
        /// As séries de um plano, por tipo na ordem do protocolo e, em cada tipo, a que cobre mais primeiro.
        func candidates(_ plane: ImagePlane) -> [(series: SeriesInfo, isMain: Bool)] {
            let slots = proto.slots.filter { $0.plane == plane }
            var kinds: [SequenceKind] = []
            for kind in slots.flatMap(\.kinds) where !kinds.contains(kind) { kinds.append(kind) }
            return kinds.flatMap { kind -> [(series: SeriesInfo, isMain: Bool)] in
                let same = series.filter { $0.plane == plane && $0.coverage != nil && $0.imageCount > 1 && SeriesClassifier.classify($0) == kind
                    && !SeriesClassifier.isCounting($0.description) }
                let longest = same.map { $0.coverage!.length }.max() ?? 0
                // O trecho é o da série em que se lê, e não o da 3D, ou da reformatação dela, que cobre um tanto mais. Um bloco curto não conta.
                func order(_ s: SeriesInfo) -> (Int, Double, Int) {
                    let length = s.coverage!.length, isRead = slots[0].prefersThick && isThick(s) && length >= 0.5 * longest
                    return (isRead ? 1 : 0, length, -(s.seriesNumber ?? 0))
                }
                return same.sorted { order($0) > order($1) }.map { ($0, slots[0].kinds.contains(kind)) }
            }
        }
        var found: [(stretch: Stretch, series: SeriesInfo)] = []
        for (one, isMain) in candidates(.axial) {
            guard var new = Stretch(one), !found.contains(where: { $0.stretch.shows(one) == true }) else { continue }
            // O contraste feito com o paciente reposicionado é do mesmo trecho do T2, em outras coordenadas.
            if !isMain, !found.isEmpty, !found.contains(where: { $0.stretch.canCompare(one) }) { continue }
            new.isMain = isMain
            found.append((new, one))
        }
        // Um trecho que só tem o sagital: o que os sagitais das outras partes não mostram.
        let sagittals = candidates(.sagittal).map(\.series)
        var shown = sagittals.filter { one in found.contains { $0.stretch.canCompare(one) && $0.stretch.range.isSame(as: one.coverage!, half: 0.5) } }
        shown = shown.filter { one in found.contains { part in bestSagittals(of: part.stretch, sagittals).contains(one.uid) } }
        for one in sagittals where !shown.contains(where: { $0.uid == one.uid }) {
            let peers = shown.filter { $0.header?.frameOfReference == one.header?.frameOfReference }.compactMap(\.coverage)
            guard let range = one.coverage, range.length > 0, range.left(without: peers) >= 0.3 * range.length, let new = Stretch(one) else { continue }
            // Em outras coordenadas, só é outro trecho se houver mais de um T2 sagital.
            if !found.isEmpty, peers.isEmpty, SeriesClassifier.classify(one) != .t2 { continue }
            found.append((new, one))
            shown.append(one)
        }
        let axial = found.filter(\.stretch.isAxial), longest = axial.map(\.stretch.range.length).max() ?? 0
        /// Abre primeiro quem tem o T2 axial, e de tamanho normal: o bloco bem menor que os outros é um acréscimo.
        func delay(_ stretch: Stretch) -> Int { stretch.isMain ? (stretch.range.length < 0.4 * longest ? 1 : 0) : (stretch.isAxial ? 2 : 3) }
        // As coordenadas de cada mesa, na ordem em que foram feitas.
        var frames: [String?: Int] = [:]
        for part in found { frames[part.stretch.frame] = min(frames[part.stretch.frame] ?? .max, part.stretch.seriesNumber) }
        return found.map { part in
            var stretch = part.stretch
            stretch.others = Set(axial.map(\.series.uid)).subtracting([part.series.uid])
            return stretch
        }.sorted {
            (delay($0), frames[$0.frame] ?? 0, -$0.center) < (delay($1), frames[$1.frame] ?? 0, -$1.center)
        }
    }

    /// Dos sagitais, os que mais mostram este trecho, um de cada tipo.
    private static func bestSagittals(of stretch: Stretch, _ sagittals: [SeriesInfo]) -> Set<String> {
        let kinds = Dictionary(grouping: sagittals.filter { stretch.canCompare($0) }, by: SeriesClassifier.classify)
        return Set(kinds.values.compactMap { same in same.max { stretch.range.shared(with: $0.coverage!) < stretch.range.shared(with: $1.coverage!) }?.uid })
    }
}

private extension ClosedRange where Bound == Double {
    var length: Double { upperBound - lowerBound }

    func shared(with other: Self) -> Double { Swift.max(0, Swift.min(upperBound, other.upperBound) - Swift.max(lowerBound, other.lowerBound)) }

    /// Esta parte da faixa mais curta (`half`), pelo menos, está na outra.
    func isSame(as other: Self, half: Double) -> Bool {
        let short = Swift.min(length, other.length)
        return short > 0 ? shared(with: other) >= half * short : contains(other.lowerBound) || other.contains(lowerBound)
    }

    /// Quanto desta faixa fica fora das outras.
    func left(without others: [Self]) -> Double {
        var free = [self]
        for other in others {
            free = free.flatMap { piece -> [Self] in
                guard piece.shared(with: other) > 0 else { return [piece] }
                return (piece.lowerBound < other.lowerBound ? [piece.lowerBound...other.lowerBound] : [])
                    + (other.upperBound < piece.upperBound ? [other.upperBound...piece.upperBound] : [])
            }
        }
        return free.map(\.length).reduce(0, +)
    }
}
