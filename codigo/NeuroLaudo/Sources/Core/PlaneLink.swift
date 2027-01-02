//  NeuroLaudo — dois MPR lado a lado, o do exame atual e o do anterior, sempre no mesmo ponto da cabeça e com a mesma inclinação.
//
//  Um complemento só pode girar os três planos de um MPR juntos, como um corpo. O usuário, não: ao girar as linhas em um plano, os outros
//  dois se inclinam e a imagem daquele fica parada. Por isso o que se iguala são os cortes, e não como cada imagem está virada.

import Foundation

/// Como está um MPR: o ponto da cruz e, de cada plano, o sentido das linhas e das colunas da imagem e o tamanho dela na tela.
struct PlanePose: Equatable, Sendable {
    var cross: Vec3
    var rows: [Vec3]
    var columns: [Vec3]
    /// Quantos milímetros da cabeça cabem em um ponto da tela. Zero: o quadro está escondido.
    var scales: [Double] = []
    var slab: PlaneSlab?

    var normals: [Vec3] { zip(rows, columns).map { $0.cross($1) } }

    /// O mesmo lugar e a mesma inclinação, a menos das casas que o IsiX perde.
    func isSamePlace(as other: PlanePose) -> Bool {
        guard rows.count == other.rows.count, columns.count == other.columns.count else { return false }
        return (cross - other.cross).length < 0.02 && zip(rows + columns, other.rows + other.columns).allSatisfy { ($0 - $1).length < 0.0005 }
    }

    /// E as imagens do mesmo tamanho, com a mesma espessura.
    func isSame(as other: PlanePose) -> Bool {
        isSamePlace(as: other) && slab == other.slab && scales.count == other.scales.count
            && zip(scales, other.scales).allSatisfy { abs($0 - $1) <= 0.002 * $0 }
    }

    /// O plano que enche a janela sozinho, se é assim que ela está.
    var alone: Int? {
        let shown = scales.indices.filter { scales[$0] > 0 }
        return scales.count == 3 && shown.count == 1 ? shown[0] : nil
    }
}

/// O que pedir a um MPR: levar a cruz e, se preciso, girar os três planos.
struct PlaneOrder: Equatable, Sendable {
    var cross: Vec3
    /// O sentido que as linhas e as colunas do primeiro plano devem ter; os outros dois vão junto. `nil`: a inclinação já está certa.
    var row: Vec3?
    var column: Vec3?
}

/// O que fazer à imagem de um plano, sem mudar o corte, para ela ficar virada como a do outro MPR e do mesmo tamanho.
struct PlaneLook: Equatable, Sendable {
    var plane: Int
    /// Quantos graus girar, como dois dedos no trackpad: positivo é no sentido anti-horário.
    var degrees: Double
    /// Por quanto multiplicar o tamanho.
    var zoom: Double
}

/// A soma de cortes de um MPR.
struct PlaneSlab: Equatable, Sendable {
    /// O modo, como o IsiX os numera: 1, o máximo (MIP); 2, o mínimo; 3, a média; 0, o volume (VR), que não é uma soma.
    var mode: Int
    var mm: Double
}

/// O que pedir ao MPR do outro exame, além do ponto e da inclinação.
enum PlanesChange: Equatable, Sendable {
    case look(PlaneLook)
    /// Encher a janela com um plano ou, se ele já a enche, trazer os três de volta.
    case fill(Int)
    case slab(PlaneSlab)
}

/// Que corte de um MPR (quem é seguido) cada plano do outro (quem segue) mostra. Escolhe-se uma vez, ao abrir, e se mantém: por muito que se
/// gire um deles, o axial não passa para o quadro do sagital.
struct PlaneLink: Equatable, Sendable {
    /// Diferenças menores que estas não se veem, e o IsiX não precisa redesenhar por elas.
    static let sameMM = 0.15
    static let sameDegrees = 0.15
    static let sameSize = 0.01

    /// A cada plano de quem segue, o de quem é seguido.
    private var partner: [Int]
    /// 1 se os dois mostram o corte pelo mesmo lado; -1, pelo lado de trás.
    private var side: [Double]

    private init(partner: [Int], side: [Double]) {
        self.partner = partner
        self.side = side
    }

    /// A escolha que deixa as imagens dos dois MPR mais parecidas; no empate, cada quadro com o mesmo quadro. `nil` se não são três planos.
    init?(_ follower: PlanePose, to leader: PlanePose, by move: RigidMove) {
        guard [follower.rows, follower.columns, leader.rows, leader.columns].allSatisfy({ $0.count == 3 }) else { return nil }
        let orders = [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]]
        var best: (link: PlaneLink, likeness: Double)?
        for order in orders {
            for code in 0..<8 {
                let link = PlaneLink(partner: order, side: (0..<3).map { code >> $0 & 1 == 0 ? 1 : -1 })
                guard let turn = link.turn(of: follower, toFollow: leader, by: move) else { continue }
                var likeness = order == orders[0] ? 0.01 : 0
                for plane in 0..<3 {
                    likeness += turn.turn(follower.rows[plane]).dot(move.turn(leader.rows[order[plane]]))
                    likeness += turn.turn(follower.columns[plane]).dot(move.turn(leader.columns[order[plane]]))
                }
                if likeness > (best?.likeness ?? -.infinity) { best = (link, likeness) }
            }
        }
        guard let found = best?.link else { return nil }
        self = found
    }

    /// O mesmo par, com quem era seguido seguindo.
    var reversed: PlaneLink {
        var back = self
        for plane in partner.indices {
            back.partner[partner[plane]] = plane
            back.side[partner[plane]] = side[plane]
        }
        return back
    }

    /// O que falta para `follower` mostrar, no exame dele, os mesmos cortes que `leader` mostra no seu. `nil`: nada.
    func order(for follower: PlanePose, toFollow leader: PlanePose, by move: RigidMove) -> PlaneOrder? {
        let cross = move.apply(leader.cross)
        guard let turn = turn(of: follower, toFollow: leader, by: move), turn.degrees > Self.sameDegrees else {
            return (cross - follower.cross).length > Self.sameMM ? PlaneOrder(cross: cross) : nil
        }
        return PlaneOrder(cross: cross, row: turn.turn(follower.rows[0]), column: turn.turn(follower.columns[0]))
    }

    /// O que fazer às imagens de `follower`, já nos mesmos cortes, para ficarem como as de `leader`. Só o que se notaria.
    func looks(of follower: PlanePose, like leader: PlanePose, by move: RigidMove) -> [PlaneLook] {
        let normals = follower.normals
        guard normals.count == 3, leader.rows.count == 3 else { return [] }
        return normals.indices.compactMap { plane in
            if follower.scales.count == 3, follower.scales[plane] == 0 { return nil }
            let model = partner[plane], now = follower.rows[plane], wanted = move.turn(leader.rows[model])
            // Visto pelo outro lado, o corte sai no espelho, e girar não ajuda.
            var degrees = side[plane] > 0 ? atan2(normals[plane].dot(now.cross(wanted)), now.dot(wanted)) * 180 / .pi : 0
            if abs(degrees) < Self.sameDegrees { degrees = 0 }
            var zoom = 1.0
            if follower.scales.count == 3, leader.scales.count == 3, follower.scales[plane] > 0, leader.scales[model] > 0 {
                zoom = follower.scales[plane] / leader.scales[model]
            }
            if abs(zoom - 1) < Self.sameSize { zoom = 1 }
            return degrees == 0 && zoom == 1 ? nil : PlaneLook(plane: plane, degrees: degrees, zoom: zoom)
        }
    }

    /// O plano de quem segue que mostra o mesmo corte que o plano `plane` de quem é seguido.
    func match(of plane: Int) -> Int? { partner.firstIndex(of: plane) }

    /// O plano de quem segue que mostra o corte que enche a janela de `leader`.
    func alone(like leader: PlanePose) -> Int? { leader.alone.flatMap(match) }

    /// A que distância as duas cruzes estão uma da outra, na mesma cabeça, e quantos graus separam os cortes.
    func gap(of follower: PlanePose, to leader: PlanePose, by move: RigidMove) -> (mm: Double, degrees: Double)? {
        guard let turn = turn(of: follower, toFollow: leader, by: move) else { return nil }
        return ((move.apply(leader.cross) - follower.cross).length, turn.degrees)
    }

    /// Quanto os planos de `follower` têm de girar. `nil` se girar não basta: eles seriam a imagem no espelho dos de `leader`.
    private func turn(of follower: PlanePose, toFollow leader: PlanePose, by move: RigidMove) -> RigidMove? {
        let theirs = follower.normals, ours = leader.normals
        guard theirs.count == 3, ours.count == 3 else { return nil }
        let wanted = (0..<3).map { move.turn(ours[partner[$0]]) * side[$0] }
        guard let turn = RigidMove.turning(theirs[0], theirs[1], to: wanted[0], wanted[1]), turn.turn(theirs[2]).dot(wanted[2]) > 0.5 else { return nil }
        return turn
    }
}

extension RigidMove {
    /// O giro que leva o sentido `x` ao sentido `u` e o plano de `x` e `y` ao de `u` e `v`. `nil` se os dois de um lado são paralelos.
    static func turning(_ x: Vec3, _ y: Vec3, to u: Vec3, _ v: Vec3) -> RigidMove? {
        func axes(_ a: Vec3, _ b: Vec3) -> [Vec3]? {
            let n = a.cross(b)
            guard a.length > 1e-8, n.length > 1e-8 else { return nil }
            let first = a * (1 / a.length), third = n * (1 / n.length)
            return [first, third.cross(first), third]
        }
        guard let from = axes(x, y), let to = axes(u, v) else { return nil }
        func line(_ part: (Vec3) -> Double) -> Vec3 { from[0] * part(to[0]) + from[1] * part(to[1]) + from[2] * part(to[2]) }
        let zero = Vec3(x: 0, y: 0, z: 0)
        return RigidMove(rotation: [line(\.x), line(\.y), line(\.z)], center: zero, target: zero)
    }
}

extension PlanePose {
    /// Um corte de uma série, como se fosse um MPR: o plano dele e os outros dois, cada um de pé, como o IsiX os põe (axial, coronal e sagital).
    init(slice row: Vec3, _ column: Vec3, cross: Vec3) {
        let axes = [row, column, row.cross(column)], orders = [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]]
        /// Quanto cada eixo do corte tem das direções esquerda, atrás e cabeça do paciente.
        func parts(_ order: [Int]) -> [Double] { [axes[order[0]].x, axes[order[1]].y, axes[order[2]].z] }
        func fit(_ order: [Int]) -> Double { parts(order).reduce(0) { $0 + abs($1) } }
        let best = orders.max { fit($0) < fit($1) } ?? orders[0]
        let (x, y, z) = { (v: [Vec3]) in (v[0], v[1], v[2]) }(zip(best, parts(best)).map { axes[$0] * ($1 < 0 ? -1 : 1) })
        self.init(cross: cross, rows: [x, x, y], columns: [y, z * -1, z * -1])
    }

    /// Como este MPR fica depois de cumprir `order`: os três planos giram juntos.
    func following(_ order: PlaneOrder) -> PlanePose {
        var out = self
        out.cross = order.cross
        guard let row = order.row, let column = order.column, let turn = RigidMove.turning(rows[0], columns[0], to: row, column) else { return out }
        out.rows = rows.map(turn.turn)
        out.columns = columns.map(turn.turn)
        return out
    }
}
