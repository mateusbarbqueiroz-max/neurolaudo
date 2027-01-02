//  NeuroLaudo — a série de cortes grossos do exame anterior ao lado do MPR do atual. Ela não se inclina e só anda de corte em corte: quem se
//  inclina é o MPR, e ela guarda o ponto que se compara, que quase nunca está bem no meio de um corte.

import Foundation
import IsiXPluginKit

@MainActor final class ThickSlices {
    let id = UUID()
    let viewer: IsiXViewer
    private let planes: SlicePlanes
    private let stack: [Int]
    private let row: Vec3, column: Vec3
    /// Qual dos três planos de `pose` é o do corte.
    let plane: Int
    /// Distância entre dois cortes, em mm.
    private let gap: Double
    /// O ponto que se compara, nas coordenadas deste exame, e o corte que o mostra.
    private(set) var point = Vec3(x: 0, y: 0, z: 0)
    private var chosen = 0
    /// Falso se a série não chega ao ponto, e o corte é só o mais próximo.
    private(set) var isInside = true

    /// `nil` se a janela não mostra uma pilha de cortes.
    init?(of viewer: IsiXViewer, at point: Vec3) {
        guard let planes = SlicePlanes(of: viewer), let first = planes.stack.first, let image = try? viewer.geometry(slice: first),
              planes.stack.allSatisfy({ SlicePlanes.tilt(planes.normals[$0], planes.normals[first]) < 1 }) else { return nil }
        self.viewer = viewer
        self.planes = planes
        stack = planes.stack
        (row, column) = (Vec3(image.rowDirection), Vec3(image.columnDirection))
        let normal = row.cross(column), normals = PlanePose(slice: row, column, cross: point).normals
        plane = normals.indices.max { abs(normals[$0].dot(normal)) < abs(normals[$1].dot(normal)) } ?? 0
        let depths = stack.map { planes.centers[$0].dot(planes.normals[first]) }
        gap = ((depths.max() ?? 0) - (depths.min() ?? 0)) / Double(max(1, stack.count - 1))
        aim(at: point)
    }

    /// O corte à mostra, como se fosse um MPR. Em outro corte, o ponto é o que fica em frente ao que se comparava. `nil` em uma imagem que não é
    /// um corte da pilha.
    var pose: PlanePose? {
        guard let slice = try? viewer.currentPosition().slice, stack.contains(slice) else { return nil }
        return pose(at: slice)
    }

    private func pose(at slice: Int) -> PlanePose {
        PlanePose(slice: row, column, cross: slice == chosen ? point : point - planes.normals[slice] * depth(of: point, from: slice))
    }

    private func depth(of point: Vec3, from slice: Int) -> Double { (point - planes.centers[slice]).dot(planes.normals[slice]) }

    /// Passa a comparar este ponto. Devolve como a série fica depois de `show`.
    @discardableResult func aim(at point: Vec3) -> PlanePose {
        self.point = point
        chosen = stack.min { abs(depth(of: point, from: $0)) < abs(depth(of: point, from: $1)) } ?? stack[0]
        isInside = abs(depth(of: point, from: chosen)) <= gap
        return pose(at: chosen)
    }

    /// Leva a janela ao corte do ponto.
    func show() {
        guard (try? viewer.currentPosition().slice) != chosen else { return }
        try? viewer.setCurrentSlice(chosen)
    }
}
