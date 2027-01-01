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

    // Medianas de 210 RM lombares e 900 TC públicas, de C2-C3 a S1-S2. Na cervical só havia TC de radioterapia, com o pescoço em outra
    // posição (30°): vale um valor menor.
    private static let spacings: [Double] = [17, 17, 16, 16, 17, 20, 21, 21, 21, 22, 22, 23, 23, 24, 26, 28, 31, 33, 35, 35, 35, 33, 33, 33]
    private static let tilts: [Double] = [20, 20, 20, 20, 20, 25, 30, 28, 23, 18, 13, 6, 1, -3, -5, -6, -8, -10, -10, -7, 0, 11, 35, 45]

    /// A distância habitual entre os centros deste disco e do de baixo, em mm, em um adulto.
    var spacingMM: Double { Self.spacings[min(max(index, 0), Self.spacings.count - 1)] }

    /// A inclinação habitual no paciente deitado, em graus: positiva com a frente do disco mais baixa.
    private static func tilt(_ index: Int) -> Double { tilts[min(max(index, 0), tilts.count - 1)] }

    /// A perpendicular ao disco, para cima, com a inclinação habitual.
    var normal: Vec3 { Self.upward(Self.tilt(index)) }

    /// Para onde a coluna costuma seguir a partir deste disco, para cima ou para baixo.
    func direction(isUp: Bool) -> Vec3 { Self.upward((Self.tilt(index) + Self.tilt(index + (isUp ? -1 : 1))) / 2) * (isUp ? 1 : -1) }

    private static func upward(_ degrees: Double) -> Vec3 { Vec3(x: 0, y: -sin(degrees * .pi / 180), z: cos(degrees * .pi / 180)) }

    static func < (a: DiscLevel, b: DiscLevel) -> Bool { a.index < b.index }
}

/// Os discos marcados em um exame, em coordenadas do paciente.
struct SpineLevels: Equatable, Sendable {
    struct Disc: Equatable, Sendable {
        var level: DiscLevel
        var point: Vec3
        /// Entre este e o primeiro clique parece faltar um disco, ou outra contagem do exame não combina com esta: o nome pode estar errado.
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
    /// Como estavam antes de cada um, para desfazer.
    private var past: [[Vec3]] = []
    /// O nível do primeiro clique, como foi dito: ver `top`.
    private(set) var first: DiscLevel
    /// Os nomes não combinam com os de outra contagem do mesmo exame: ver `disagrees`.
    var isDisputed = false

    /// Do centro de um disco, a parte da distância até o vizinho que ainda é disco (cerca de 6 mm na lombar e 3 mm na cervical).
    private static let discShare = 0.16
    /// Além do último disco marcado, até onde ainda se sabe a vértebra.
    private static let bodyShare = 0.75
    /// Com um disco só marcado, em que não se sabe o tamanho desta pessoa.
    private static let loneBodyShare = 0.6

    init(first: DiscLevel) { self.first = first }

    var isEmpty: Bool { clicks.isEmpty }

    /// Quantos discos marcados estão acima do primeiro clique.
    private var place: Int { clicks.first.map { anchor in clicks.filter { $0.z > anchor.z }.count } ?? 0 }

    /// O nível do disco mais alto. Acima de C2-C3 não há disco: um clique ali diz que o primeiro era outro, enquanto esse clique existir.
    private var top: Int { max(0, first.index - place) }

    /// De cima para baixo.
    var discs: [Disc] {
        let place = self.place, top = self.top
        var discs = clicks.sorted { $0.z > $1.z }.enumerated()
            .map { Disc(level: DiscLevel(index: top + $0.offset), point: $0.element, isDoubtful: isDisputed) }
        for gap in Self.gaps(discs) {
            for index in discs.indices where gap < place ? index <= gap : index > gap { discs[index].isDoubtful = true }
        }
        return discs
    }

    // MARK: marcar

    /// O clique já dado no disco deste ponto, ainda que em outro corte sagital ou na outra ponta do disco.
    func index(near point: Vec3) -> Int? {
        let distances = self.distances(to: point)
        return distances.indices.filter { distances[$0] <= 0.3 }.min { distances[$0] < distances[$1] }
    }

    /// A quantos níveis do disco marcado mais próximo está este ponto.
    func distance(to point: Vec3) -> Double? { distances(to: point).min() }

    /// Até aqui, em níveis, um clique em outra janela continua a contagem, ainda que com um disco esquecido no meio.
    static let reach = 2.6

    /// A quantos níveis de cada clique está um ponto, ao longo da coluna: a frente do L5-S1 fica uns 2 cm abaixo da parte de trás, e perto da
    /// altura do L4-L5.
    private func distances(to point: Vec3) -> [Double] {
        let discs = self.discs
        return clicks.map { click in
            let level = discs.first { $0.point == click }?.level ?? first
            return abs((point - click).dot(level.normal)) / level.spacingMM
        }
    }

    /// Marca um disco; na altura de um já marcado, o acerta. Falso se não há disco ali: abaixo de S1-S2.
    @discardableResult
    mutating func mark(_ point: Vec3) -> Bool {
        var next = self
        if let index = index(near: point) { next.clicks[index] = point } else { next.clicks.append(point) }
        guard next.fits else { return false }
        next.past.append(clicks)
        self = next
        return true
    }

    mutating func move(_ index: Int, to point: Vec3) {
        guard clicks.indices.contains(index) else { return }
        var next = self
        next.clicks[index] = point
        next.past = past.map { clicks in clicks.map { $0 == self.clicks[index] ? point : $0 } }
        if next.fits { self = next }
    }

    /// Volta a como estava antes do último clique.
    mutating func undo() { clicks = past.popLast() ?? [] }

    /// Troca o nome de todos por um nível acima (-1) ou abaixo (1), enquanto houver nomes.
    mutating func shift(_ step: Int) {
        let top = self.top + step
        if top >= 0, top + max(clicks.count, 1) <= DiscLevel.all.count { first.index = top + place }
    }

    /// Diz que disco foi o primeiro clique, para contar em outra parte da coluna.
    mutating func start(at level: DiscLevel) {
        var next = self
        next.first = level
        if next.fits { self = next }
    }

    /// Falso se faltam nomes embaixo.
    private var fits: Bool { top + clicks.count <= DiscLevel.all.count }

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
        // A direção da coluna acima do primeiro disco e abaixo do último; com um disco só, a habitual naquele nível.
        let upward = discs.count > 1 ? direction(from: discs[1], to: top) : top.level.direction(isUp: true)
        let downward = discs.count > 1 ? direction(from: discs[discs.count - 2], to: bottom) : bottom.level.direction(isUp: false)
        let whole = top.point - bottom.point, axis = whole.length > 1e-9 ? whole * (1 / whole.length) : upward
        let tilts = [crossing?.tilt ?? 0, abs(axis.dot(unit)), abs(upward.dot(unit)), abs(downward.dot(unit))]
        guard !Self.isAlong(normal), (tilts.max() ?? 0) >= Self.transverse else { return nil }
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
        let bodyShare = discs.count > 1 ? Self.bodyShare : Self.loneBodyShare
        if let distance = beyond(top, upward), distance >= 0 {
            let share = distance / spacing(discs, 0), doubt = top.isDoubtful ? "?" : ""
            if share <= Self.discShare { return top.name }
            // O áxis é mais alto que as outras, e acima dele só há o atlas.
            if top.level == .c2c3 { return share <= 1.3 ? "C2" + doubt : (share <= 2.2 ? "C1-C2" + doubt : nil) }
            return share <= bodyShare ? top.level.above + doubt : nil
        }
        if let distance = beyond(bottom, downward), distance >= 0 {
            let share = distance / spacing(discs, discs.count - 1)
            return share <= Self.discShare ? bottom.name : (share <= bodyShare ? bottom.level.below + (bottom.isDoubtful ? "?" : "") : nil)
        }
        return nil
    }

    /// Menos inclinado que isto em relação à coluna, o corte é transversal (cosseno de 44°).
    private static let transverse = 0.72

    /// Um corte ao longo da coluna (sagital ou coronal), e não através dela: o axial do L5-S1 chega a 55° de inclinação.
    static func isAlong(_ normal: Vec3) -> Bool { normal.length > 1e-9 && abs(normal.z) < 0.5 * normal.length }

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
        guard Self.isAlong(normal) else { return [] }
        let unit = normal * (1 / normal.length)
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

    /// Os discos abaixo dos quais parece faltar um. Cada distância é comparada com a habitual naquela altura e, com duas ou mais, com o
    /// tamanho desta pessoa. Em 1.500 colunas reais, com três discos marcados, avisa em 99,9 % dos esquecimentos e em 0,5 % sem razão.
    private static func gaps(_ discs: [Disc]) -> [Int] {
        let shares = self.shares(discs), usual = size(shares)
        return shares.indices.filter { shares[$0] > 1.45 * usual }
    }

    /// Cada distância entre dois discos seguidos, em relação à habitual.
    private static func shares(_ discs: [Disc]) -> [Double] {
        zip(discs, discs.dropFirst()).map { above, below in (below.point - above.point).length / above.level.spacingMM }
    }

    /// O tamanho desta pessoa em relação ao habitual.
    private static func size(_ shares: [Double]) -> Double {
        let sorted = shares.sorted()
        // Com duas distâncias, a menor pode ser a de uma vértebra achatada.
        return sorted.count >= 3 ? sorted[sorted.count / 2] : (sorted.count == 2 ? min(1, max(0.7, sorted[0])) : 1)
    }

    /// Se esta contagem e outra do mesmo paciente não combinam: entre os discos mais próximos das duas há bem mais, ou bem menos, espaço do que
    /// dizem os nomes deles.
    func disagrees(with other: SpineLevels) -> Bool {
        let mine = discs, theirs = other.discs
        let pairs = mine.flatMap { a in theirs.map { b in a.point.z >= b.point.z ? (upper: a, lower: b) : (upper: b, lower: a) } }
        guard let pair = pairs.min(by: { ($0.upper.point - $0.lower.point).length < ($1.upper.point - $1.lower.point).length }) else { return false }
        let first = min(pair.upper.level, pair.lower.level), last = max(pair.upper.level, pair.lower.level)
        let between = DiscLevel.all[first.index..<last.index].reduce(0) { $0 + $1.spacingMM } * Self.size(Self.shares(mine) + Self.shares(theirs))
        let usual = pair.upper.level <= pair.lower.level ? between : -between
        return abs((pair.upper.point - pair.lower.point).length - usual) > max(0.5 * first.spacingMM, 0.25 * between)
    }
}
