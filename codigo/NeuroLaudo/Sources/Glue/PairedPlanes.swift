//  NeuroLaudo — o MPR do exame anterior ao lado do MPR do atual, os dois sempre no mesmo ponto da cabeça e com a mesma inclinação.
//
//  A posição em milímetros de um exame não vale no outro: os dois volumes são encaixados pela imagem (`Core/RigidMatch.swift`), uma vez.
//  Depois disso, mexer em um dos MPR (a cruz, a inclinação, os cortes) leva o outro junto.

import Foundation
import IsiXPluginKit

@MainActor final class PairedPlanes {
    /// O MPR do exame atual e o do anterior.
    let current: IsiXMPRWindow
    let prior: IsiXMPRWindow
    /// Leva um ponto do exame atual ao mesmo ponto do anterior.
    let move: RigidMove

    /// Que plano do anterior mostra o corte de cada plano do atual.
    private var link: PlaneLink?
    /// Os que se mexeram e ainda não foram seguidos.
    private var waiting: Set<UUID> = []
    /// Como o complemento deixou cada um da última vez: o IsiX também avisa do que não foi o usuário que fez.
    private var placed: [UUID: PlanePose] = [:]
    private var rest: Task<Void, Never>?
    /// O complemento moveu um deles depois do último registro.
    private var hasMoved = false

    init(current: IsiXMPRWindow, prior: IsiXMPRWindow, move: RigidMove) {
        self.current = current
        self.prior = prior
        self.move = move
    }

    deinit { rest?.cancel() }

    func contains(_ id: UUID) -> Bool { id == current.id || id == prior.id }

    // MARK: um segue o outro

    /// Um dos MPR se mexeu. Enquanto o usuário arrasta a cruz, o IsiX avisa a cada instante, e mover o outro MPR custa redesenhar os três
    /// planos dele: entre uma vez e a seguinte o IsiX fica livre pelo mesmo tempo que isso levou.
    func changed(_ id: UUID) {
        guard contains(id) else { return }
        waiting.insert(id)
        guard rest == nil else { return }
        let start = ProcessInfo.processInfo.systemUptime
        follow()
        let spent = ProcessInfo.processInfo.systemUptime - start
        rest = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(max(spent, 0.01) * 1_000_000_000))
            guard let self, !Task.isCancelled else { return }
            self.rest = nil
            if let next = self.waiting.first { return self.changed(next) }
            self.report(spent)
        }
    }

    private func follow() {
        let moved = [current, prior].filter { waiting.contains($0.id) }
        waiting = []
        for leader in moved {
            guard let pose = Self.pose(leader) else { continue }
            if let put = placed[leader.id], put.isSame(as: pose) { continue }
            bring(leader.id == current.id ? prior : current, to: leader)
            return
        }
    }

    /// Para o registro: se os dois ficaram juntos.
    private func report(_ seconds: Double) {
        guard hasMoved else { return }
        hasMoved = false
        guard let link, let own = Self.pose(current), let other = Self.pose(prior), let gap = link.gap(of: other, to: own, by: move) else { return }
        PluginLog.note("MPR dos dois exames a \(Fmt.mm(gap.mm)) e \(Fmt.number(gap.degrees, decimals: 1)) graus um do outro, em \(Int(seconds * 1000)) ms")
    }

    /// Leva `follower` ao ponto e à inclinação de `leader`. Falso se o IsiX não o moveu.
    @discardableResult
    func bring(_ follower: IsiXMPRWindow, to leader: IsiXMPRWindow) -> Bool {
        let isCurrent = leader.id == current.id, way = isCurrent ? move : move.inverse
        guard let own = Self.pose(leader), let other = Self.pose(follower) else { return false }
        if link == nil {
            let first = PlaneLink(other, to: own, by: way)
            link = isCurrent ? first : first?.reversed
        }
        guard let link = isCurrent ? link : link?.reversed else { return false }
        placed[leader.id] = nil
        guard let order = link.order(for: other, toFollow: own, by: way) else { return true }
        do {
            if let row = order.row, let column = order.column, let index = try follower.snapshot().planes.first?.index {
                let arm = 50.0
                try follower.align(index, through: Self.vector(order.cross), Self.vector(order.cross + row * arm), Self.vector(order.cross + column * arm))
            } else {
                try follower.moveCross(to: Self.vector(order.cross))
            }
            placed[follower.id] = Self.pose(follower)
            hasMoved = true
            return true
        } catch {
            PluginLog.note("MPR do outro exame parado: \(error)")
            return false
        }
    }

    /// Espera o que falta seguir (para os testes).
    func settled() async {
        while let rest { await rest.value }
    }

    /// Como está um MPR. `nil` se ele ainda está abrindo ou se não é o que gira os três planos juntos (o ortogonal e o curvo não giram).
    static func pose(_ window: IsiXMPRWindow) -> PlanePose? {
        guard let shown = try? window.snapshot(), shown.kind == .oblique, let cross = shown.cross, shown.planes.count == 3 else { return nil }
        return PlanePose(cross: Vec3(cross), rows: shown.planes.map { Vec3($0.geometry.rowDirection) }, columns: shown.planes.map { Vec3($0.geometry.columnDirection) })
    }

    private static func vector(_ v: Vec3) -> IsiXVector3 { IsiXVector3(x: v.x, y: v.y, z: v.z) }

    // MARK: o volume de uma série aberta

    /// A série de uma janela, reduzida para o encaixe. `nil` se ela não é um volume.
    static func volume(of viewer: IsiXViewer) async -> CoarseVolume? {
        guard let planes = SlicePlanes(of: viewer), let any = planes.stack.first, let image = try? viewer.geometry(slice: any),
              let volume = planes.volume(pixel: min(image.columnSpacing, image.rowSpacing)), let corner = try? viewer.geometry(slice: volume.slices[0]),
              var builder = CoarseVolumeBuilder(width: corner.columns, height: corner.rows, columnSpacing: corner.columnSpacing, rowSpacing: corner.rowSpacing,
                                                position: Vec3(corner.imagePosition), rowDirection: Vec3(corner.rowDirection),
                                                columnDirection: Vec3(corner.columnDirection), step: volume.step) else { return nil }
        for slice in volume.slices {
            guard !Task.isCancelled, let pixels = (try? viewer.image(slice: slice))?.scalarPixels, pixels.width == corner.columns,
                  pixels.height == corner.rows else { return nil }
            builder.add(pixels.samples)
            // A tela continua respondendo enquanto os cortes são lidos.
            await Task.yield()
        }
        return builder.result
    }
}
