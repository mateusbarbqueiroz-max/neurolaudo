//  NeuroLaudo — dois MPR lado a lado, o do exame atual e o do anterior, sempre no mesmo ponto da cabeça e com a mesma inclinação.
//
//  O IsiX move os três planos de um MPR juntos, como um corpo só: basta dizer a um plano por que pontos ele passa. Aqui se decide que plano
//  de uma janela corresponde a qual da outra e por onde ele tem de passar.

import Foundation

/// Como está um MPR: o ponto da cruz e, de cada plano, o sentido das linhas e das colunas da imagem.
struct PlanePose: Equatable, Sendable {
    var cross: Vec3
    var rows: [Vec3]
    var columns: [Vec3]

    var normals: [Vec3] { zip(rows, columns).map { $0.cross($1) } }

    /// O mesmo lugar e a mesma inclinação, a menos das casas que o IsiX perde.
    func isSame(as other: PlanePose) -> Bool {
        guard rows.count == other.rows.count, columns.count == other.columns.count else { return false }
        return (cross - other.cross).length < 0.02 && zip(rows + columns, other.rows + other.columns).allSatisfy { ($0 - $1).length < 0.0005 }
    }
}

/// O que pedir ao outro MPR.
struct PlaneOrder: Equatable, Sendable {
    /// Um plano, pelo sentido que as linhas e as colunas dele devem ter. Os outros dois vão junto.
    struct Turn: Equatable, Sendable {
        var plane: Int
        var row: Vec3
        var column: Vec3
    }

    var cross: Vec3
    /// `nil`: a inclinação já está certa, e basta levar a cruz.
    var turn: Turn?
}

enum PlaneLink {
    /// Diferenças menores que estas não se veem, e o IsiX não precisa redesenhar por elas.
    static let sameMM = 0.15
    static let sameDegrees = 0.15

    /// O que falta para `other` mostrar, no exame dele, o mesmo que `own` mostra no seu. `nil`: nada.
    static func order(for other: PlanePose, toFollow own: PlanePose, by move: RigidMove) -> PlaneOrder? {
        guard own.rows.count == other.rows.count, own.columns.count == own.rows.count, other.columns.count == other.rows.count, !own.rows.isEmpty else { return nil }
        let cross = move.apply(own.cross), wanted = zip(own.rows, own.columns).map { (row: move.turn($0), column: move.turn($1)) }
        let pairs = partners(other, wanted)
        /// O plano que se usa para girar: o que já está mais perto do que deve mostrar.
        func off(_ plane: Int) -> Double {
            let goal = facing(other, plane, wanted[pairs[plane]])
            return max(angle(other.rows[plane], goal.row), angle(other.columns[plane], goal.column))
        }
        let worst = other.rows.indices.map(off).max() ?? 0
        let plane = other.rows.indices.min { off($0) < off($1) } ?? 0
        let isFar = (cross - other.cross).length > sameMM
        guard worst > sameDegrees else { return isFar ? PlaneOrder(cross: cross, turn: nil) : nil }
        let goal = facing(other, plane, wanted[pairs[plane]])
        return PlaneOrder(cross: cross, turn: PlaneOrder.Turn(plane: plane, row: goal.row, column: goal.column))
    }

    /// A cada plano de `other`, o de `own` que ele deve mostrar. O IsiX põe o plano em que a série foi feita no primeiro quadro: com uma
    /// série sagital e uma axial, o axial está em quadros diferentes.
    private static func partners(_ other: PlanePose, _ wanted: [(row: Vec3, column: Vec3)]) -> [Int] {
        let theirs = other.normals, ours = wanted.map { $0.row.cross($0.column) }
        let orders = ours.count == 3 ? [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]] : [Array(ours.indices)]
        func fit(_ order: [Int]) -> Double { order.indices.reduce(0) { $0 + abs(theirs[$1].dot(ours[order[$1]])) } }
        // No empate, cada um com o do mesmo quadro.
        return orders.max { fit($0) + ($0 == orders[0] ? 1e-6 : 0) < fit($1) + ($1 == orders[0] ? 1e-6 : 0) } ?? Array(ours.indices)
    }

    /// O sentido das linhas e das colunas que o plano `plane` de `other` deve ter: o do plano que ele mostra, na volta de 90 graus (ou
    /// espelhado) mais perto de como a imagem já está. Assim ela não vira de ponta-cabeça quando as duas séries têm planos diferentes.
    private static func facing(_ other: PlanePose, _ plane: Int, _ wanted: (row: Vec3, column: Vec3)) -> (row: Vec3, column: Vec3) {
        let axes = [wanted.row, wanted.column, wanted.row * -1, wanted.column * -1]
        let row = axes.max { $0.dot(other.rows[plane]) < $1.dot(other.rows[plane]) } ?? wanted.row
        let column = axes.filter { abs($0.dot(row)) < 0.5 }.max { $0.dot(other.columns[plane]) < $1.dot(other.columns[plane]) } ?? wanted.column
        return (row, column)
    }

    private static func angle(_ a: Vec3, _ b: Vec3) -> Double {
        // Pelo seno, que não perde a precisão nos ângulos pequenos.
        atan2(a.cross(b).length, a.dot(b)) * 180 / .pi
    }
}

extension PlanePose {
    /// Como este MPR fica depois de cumprir `order`: os três planos giram juntos.
    func following(_ order: PlaneOrder) -> PlanePose {
        var out = self
        out.cross = order.cross
        guard let turn = order.turn, rows.indices.contains(turn.plane) else { return out }
        func basis(_ row: Vec3, _ column: Vec3) -> [Vec3] {
            let u = row * (1 / row.length), n = row.cross(column)
            let w = n * (1 / n.length)
            return [u, w.cross(u), w]
        }
        let from = basis(rows[turn.plane], columns[turn.plane]), to = basis(turn.row, turn.column)
        func rotate(_ v: Vec3) -> Vec3 { (0..<3).reduce(Vec3(x: 0, y: 0, z: 0)) { $0 + to[$1] * from[$1].dot(v) } }
        out.rows = rows.map(rotate)
        out.columns = columns.map(rotate)
        return out
    }
}
