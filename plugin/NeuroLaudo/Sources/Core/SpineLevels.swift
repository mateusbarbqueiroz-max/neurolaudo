//  NeuroLaudo — os níveis da coluna: os discos marcados no sagital, o nome de cada um e o nível em que cada corte está.
//
//  O usuário clica nos discos, em qualquer ordem. O primeiro tem um nome (L5-S1 na lombar, C2-C3 na cervical), e o lugar dos outros em
//  relação a ele dá o nome deles. O nome do primeiro se troca: numa vértebra de transição, quem decide é o médico.

import Foundation

/// Um disco, de C2-C3 a S1-S2.
struct DiscLevel: Hashable, Comparable, Sendable {
    private static let vertebrae = (2...7).map { "C\($0)" } + (1...12).map { "T\($0)" } + (1...5).map { "L\($0)" } + ["S1", "S2"]
    static let all = (0..<(vertebrae.count - 1)).map { DiscLevel(index: $0) }
    static let c2c3 = DiscLevel(index: 0), t12l1 = DiscLevel(index: 17), l5s1 = DiscLevel(index: 22)

    var index: Int

    var above: String { Self.vertebrae[index] }
    var below: String { Self.vertebrae[index + 1] }
    var name: String { above + "-" + below }

    /// A distância habitual entre os centros deste disco e do vizinho, em mm, em um adulto.
    var spacingMM: Double {
        switch index {
        case ..<5: return 17
        case ..<17: return 14 + Double(index)
        default: return 36
        }
    }

    static func < (a: DiscLevel, b: DiscLevel) -> Bool { a.index < b.index }
}

/// Os discos marcados em um exame, em coordenadas do paciente.
struct SpineLevels: Equatable, Sendable {
    struct Disc: Equatable, Sendable {
        var level: DiscLevel
        var point: Vec3
        /// Entre este e o primeiro clique parece faltar um disco: o nome pode estar um nível errado.
        var isDoubtful = false

        var name: String { level.name + (isDoubtful ? "?" : "") }
    }

    /// O nome de um disco escrito ao lado da coluna, em um corte sagital ou coronal.
    struct SideLabel: Equatable, Sendable {
        var text: String
        /// O disco e o lugar do texto, no plano do corte.
        var disc: Vec3
        var place: Vec3
    }

    /// Os cliques, na ordem em que foram dados.
    private(set) var clicks: [Vec3] = []
    /// O nível do primeiro clique.
    private(set) var first: DiscLevel

    /// Do centro de um disco, a parte da distância até o vizinho que ainda é disco (cerca de 6 mm na lombar e 3 mm na cervical).
    private static let discShare = 0.16
    /// Além do último disco marcado, até onde ainda se sabe a vértebra.
    private static let bodyShare = 0.85

    init(first: DiscLevel) { self.first = first }

    var isEmpty: Bool { clicks.isEmpty }

    /// De cima para baixo.
    var discs: [Disc] {
        guard let anchor = clicks.first else { return [] }
        let place = clicks.filter { $0.z > anchor.z }.count, top = first.index - place
        var discs = clicks.sorted { $0.z > $1.z }.enumerated().map { Disc(level: DiscLevel(index: top + $0.offset), point: $0.element) }
        for gap in Self.gaps(discs) {
            for index in discs.indices where gap < place ? index <= gap : index > gap { discs[index].isDoubtful = true }
        }
        return discs
    }

    // MARK: marcar

    /// O clique já dado na altura deste ponto: é o mesmo disco, ainda que em outro corte sagital.
    func index(near point: Vec3) -> Int? { nearest(to: point, within: 0.3) }

    /// Se este ponto é de um disco marcado ou do vizinho de um deles.
    func reaches(_ point: Vec3) -> Bool { nearest(to: point, within: 1.6) != nil }

    /// O clique mais próximo na altura, até esta parte da distância habitual entre dois discos.
    private func nearest(to point: Vec3, within share: Double) -> Int? {
        let discs = self.discs
        func gap(_ index: Int) -> Double { abs(clicks[index].z - point.z) }
        func isClose(_ index: Int) -> Bool {
            gap(index) <= share * (discs.first { $0.point == clicks[index] }?.level ?? first).spacingMM
        }
        return clicks.indices.filter(isClose).min { gap($0) < gap($1) }
    }

    /// Marca um disco; na altura de um já marcado, o acerta. Falso se não há disco ali: abaixo de S1-S2.
    @discardableResult
    mutating func mark(_ point: Vec3) -> Bool {
        if let index = index(near: point) {
            clicks[index] = point
            return true
        }
        var next = self
        next.clicks.append(point)
        guard next.settle() else { return false }
        self = next
        return true
    }

    mutating func move(_ index: Int, to point: Vec3) {
        guard clicks.indices.contains(index) else { return }
        var next = self
        next.clicks[index] = point
        if next.settle() { self = next }
    }

    /// Tira o último clique.
    mutating func undo() { _ = clicks.popLast() }

    /// Troca o nome de todos por um nível acima (-1) ou abaixo (1), enquanto houver nomes.
    mutating func shift(_ step: Int) {
        var next = self
        next.first.index += step
        let names = next.range
        if names.lowerBound >= 0, names.upperBound < DiscLevel.all.count { self = next }
    }

    /// Diz que disco foi o primeiro clique, para contar em outra parte da coluna.
    mutating func start(at level: DiscLevel) {
        var next = self
        next.first = level
        if next.settle() { self = next }
    }

    /// Do primeiro ao último nome em uso.
    private var range: ClosedRange<Int> {
        guard let anchor = clicks.first else { return first.index...first.index }
        let top = first.index - clicks.filter { $0.z > anchor.z }.count
        return top...(top + clicks.count - 1)
    }

    /// Acima de C2-C3 não há disco: um clique ali diz que o primeiro era outro. Falso se os nomes não cabem.
    private mutating func settle() -> Bool {
        if range.lowerBound < 0 { first.index -= range.lowerBound }
        return range.upperBound < DiscLevel.all.count
    }

    // MARK: o nível de um corte

    /// O que escrever em um corte transversal: o disco ("L4-L5") ou a vértebra ("L4") que ele cruza. `nil` fora do que foi marcado e nos
    /// cortes ao longo da coluna. `origin` e `center`: dois pontos do plano, o segundo no meio da imagem.
    func label(origin: Vec3, normal: Vec3, center: Vec3) -> String? {
        let discs = self.discs
        guard let top = discs.first, let bottom = discs.last, normal.length > 1e-9 else { return nil }
        let unit = normal * (1 / normal.length), heights = discs.map { ($0.point - origin).dot(unit) }
        // Onde o plano cruza a coluna; se em mais de um lugar, o mais perto do meio da imagem.
        var crossing: (index: Int, share: Double, distance: Double, tilt: Double)?
        for index in discs.indices.dropLast() where heights[index] * heights[index + 1] <= 0 && heights[index] != heights[index + 1] {
            let share = heights[index] / (heights[index] - heights[index + 1]), step = discs[index + 1].point - discs[index].point
            let distance = (discs[index].point + step * share - center).length
            if distance < crossing?.distance ?? .infinity { crossing = (index, share, distance, abs(step.dot(unit)) / max(step.length, 1e-9)) }
        }
        let whole = top.point - bottom.point, axis = whole.length > 1e-9 ? whole * (1 / whole.length) : Vec3(x: 0, y: 0, z: 1)
        guard max(crossing?.tilt ?? 0, abs(axis.dot(unit))) >= Self.transverse else { return nil }
        if let crossing {
            let above = discs[crossing.index], below = discs[crossing.index + 1]
            if crossing.share <= Self.discShare { return above.name }
            if crossing.share >= 1 - Self.discShare { return below.name }
            return above.level.below + (above.isDoubtful || below.isDoubtful ? "?" : "")
        }
        // Acima do primeiro disco ou abaixo do último, na direção da coluna ali.
        func beyond(_ disc: Disc, _ direction: Vec3) -> Double? {
            let along = direction.dot(unit)
            return abs(along) < 0.3 ? nil : (origin - disc.point).dot(unit) / along
        }
        let upward = discs.count > 1 ? direction(from: discs[1], to: top) : axis
        if let distance = beyond(top, upward), distance >= 0 {
            let share = distance / spacing(discs, 0), doubt = top.isDoubtful ? "?" : ""
            if share <= Self.discShare { return top.name }
            // O áxis é mais alto que as outras, e acima dele só há o atlas.
            if top.level == .c2c3 { return share <= 1.3 ? "C2" + doubt : (share <= 2.2 ? "C1-C2" + doubt : nil) }
            return share <= Self.bodyShare ? top.level.above + doubt : nil
        }
        let downward = discs.count > 1 ? direction(from: discs[discs.count - 2], to: bottom) : axis * -1
        if let distance = beyond(bottom, downward), distance >= 0 {
            let share = distance / spacing(discs, discs.count - 1)
            return share <= Self.discShare ? bottom.name : (share <= Self.bodyShare ? bottom.level.below + (bottom.isDoubtful ? "?" : "") : nil)
        }
        return nil
    }

    /// Menos inclinado que isto em relação à coluna, o corte é transversal (cosseno de 44°).
    private static let transverse = 0.72

    private func direction(from a: Disc, to b: Disc) -> Vec3 {
        let step = b.point - a.point
        return step * (1 / max(step.length, 1e-9))
    }

    /// A distância do disco `index` ao vizinho marcado; sem vizinho, ou se falta um no meio, a habitual.
    private func spacing(_ discs: [Disc], _ index: Int) -> Double {
        let usual = discs[index].level.spacingMM
        let near = [index - 1, index + 1].filter(discs.indices.contains).map { (discs[$0].point - discs[index].point).length }.min() ?? usual
        return near > 1.6 * usual ? usual : near
    }

    /// O nome de cada disco, na frente da coluna (sagital) ou ao lado dela (coronal); vazio em um corte transversal.
    func sideLabels(origin: Vec3, normal: Vec3) -> [SideLabel] {
        guard normal.length > 1e-9 else { return [] }
        let unit = normal * (1 / normal.length)
        guard abs(unit.z) < Self.transverse else { return [] }
        let isSagittal = abs(unit.x) >= abs(unit.y), wanted = isSagittal ? Vec3(x: 0, y: -1, z: 0) : Vec3(x: 1, y: 0, z: 0)
        let inside = wanted - unit * wanted.dot(unit), side = inside * (1 / max(inside.length, 1e-9))
        return discs.map { disc in
            let point = disc.point - unit * (disc.point - origin).dot(unit)
            return SideLabel(text: disc.name, disc: point, place: point + side * (disc.level.spacingMM * (isSagittal ? 0.62 : 0.85)))
        }
    }

    // MARK: conferência

    /// Os dois discos marcados entre os quais parece faltar um.
    var missing: (above: DiscLevel, below: DiscLevel)? {
        let discs = self.discs
        return Self.gaps(discs).first.map { (discs[$0].level, discs[$0 + 1].level) }
    }

    /// Os discos abaixo dos quais parece faltar um. Cada distância é comparada com a habitual naquela altura e, com três ou mais, com o
    /// tamanho desta pessoa.
    private static func gaps(_ discs: [Disc]) -> [Int] {
        let shares = zip(discs, discs.dropFirst()).map { above, below in (below.point - above.point).length / above.level.spacingMM }
        let sorted = shares.sorted(), usual = sorted.count >= 3 ? sorted[sorted.count / 2] : 1
        return shares.indices.filter { shares[$0] > 1.55 * usual }
    }
}
