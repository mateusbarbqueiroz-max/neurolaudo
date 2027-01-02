//  NeuroLaudo — o MPR do exame anterior ao lado do MPR do atual, os dois sempre no mesmo ponto da cabeça, com a mesma inclinação, o mesmo
//  tamanho e a mesma espessura.
//
//  A posição em milímetros de um exame não vale no outro: os dois volumes são encaixados pela imagem (`Core/RigidMatch.swift`), uma vez.
//  Depois disso, mexer em um dos MPR leva o outro junto.

import Foundation
import IsiXPluginKit

@MainActor final class PairedPlanes {
    /// O MPR de um exame e a série de que foi feito.
    struct Side {
        var window: IsiXMPRWindow
        var place: SeriesPlace
    }

    let current: Side
    let prior: Side
    /// Leva um ponto do exame atual ao mesmo ponto do anterior.
    let move: RigidMove

    /// Que plano do anterior mostra o corte de cada plano do atual.
    private var link: PlaneLink?
    /// Os que se mexeram e ainda não foram seguidos.
    private var waiting: Set<UUID> = []
    /// Como o complemento deixou cada um da última vez: o IsiX também avisa do que não foi o usuário que fez.
    private var placed: [UUID: PlanePose] = [:]
    /// O tamanho da janela de cada um, quando o complemento o olhou pela última vez.
    private var sizes: [UUID: [Double]] = [:]
    /// A espessura pedida a cada um, desde que não é nele que se mexe: o IsiX pode arredondá-la, e não adianta pedir de novo.
    private var slabs: [UUID: PlaneSlab] = [:]
    private var rest: Task<Void, Never>?
    /// O complemento moveu um deles depois do último registro.
    private var hasMoved = false
    private weak var desk: DeskManaging?

    init(current: Side, prior: Side, move: RigidMove, desk: DeskManaging?) {
        self.current = current
        self.prior = prior
        self.move = move
        self.desk = desk
    }

    deinit { rest?.cancel() }

    func contains(_ id: UUID) -> Bool { id == current.window.id || id == prior.window.id }

    /// O MPR feito desta série.
    func side(of place: SeriesPlace) -> Side? { [current, prior].first { $0.place == place } }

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
        let moved = [current, prior].filter { waiting.contains($0.window.id) }
        waiting = []
        for side in moved {
            let id = side.window.id, before = sizes[id]
            guard let pose = pose(side) else { continue }
            let put = placed[id]
            if let put, put.isSame(as: pose) { continue }
            // A janela mudou de tamanho, e a imagem com ela: isso não é o zoom de quem lê, e quem se acerta é ela.
            let isResized = before != nil && before != sizes[id] && put?.isSamePlace(as: pose) == true
            bring(to: isResized ? (id == current.window.id ? prior : current).window.id : id)
            return
        }
    }

    /// Para o registro: se os dois ficaram juntos.
    private func report(_ seconds: Double) {
        guard hasMoved else { return }
        hasMoved = false
        guard let link, let own = pose(current), let other = pose(prior), let gap = link.gap(of: other, to: own, by: move) else { return }
        PluginLog.note("MPR dos dois exames a \(Fmt.mm(gap.mm)) e \(Fmt.number(gap.degrees, decimals: 1)) graus um do outro, em \(Int(seconds * 1000)) ms; "
            + (link.looks(of: other, like: own, by: move).isEmpty ? "imagens iguais" : "imagens viradas ou de outro tamanho"))
    }

    /// Deixa o outro MPR como este. Falso se o IsiX não o moveu.
    @discardableResult
    func bring(to id: UUID) -> Bool {
        let isCurrent = id == current.window.id, way = isCurrent ? move : move.inverse
        let leader = isCurrent ? current : prior, follower = isCurrent ? prior : current
        guard let own = pose(leader), var other = pose(follower) else { return false }
        if link == nil {
            let first = PlaneLink(other, to: own, by: way)
            link = isCurrent ? first : first?.reversed
        }
        guard let link = isCurrent ? link : link?.reversed else { return false }
        placed[id] = nil
        slabs[id] = nil
        if let order = link.order(for: other, toFollow: own, by: way) {
            do {
                let window = follower.window
                if let row = order.row, let column = order.column, let index = try window.snapshot().planes.first?.index {
                    let arm = 50.0
                    try window.align(index, through: Self.vector(order.cross), Self.vector(order.cross + row * arm), Self.vector(order.cross + column * arm))
                } else {
                    try window.moveCross(to: Self.vector(order.cross))
                }
                hasMoved = true
            } catch {
                PluginLog.note("MPR do outro exame parado: \(error)")
                return false
            }
            other = pose(follower) ?? other
        }
        func change(_ change: PlanesChange) {
            desk?.changePlanes(of: follower.place, change)
            hasMoved = true
            other = pose(follower) ?? other
        }
        if let slab = own.slab, let before = other.slab, slab != before, slab.mode != 0, before.mode != 0, slab != slabs[follower.window.id] {
            slabs[follower.window.id] = slab
            change(.slab(slab))
        }
        // Um duplo clique encheu a janela com um plano ou trouxe os três de volta.
        let alone = link.alone(like: own)
        if alone != other.alone {
            for plane in [other.alone, alone].compactMap({ $0 }) { change(.fill(plane)) }
        }
        // Um quadro por vez: com o zoom dos três ligado no IsiX, ampliar um amplia os outros.
        var done: PlaneLook?
        for _ in 0..<4 {
            guard let look = link.looks(of: other, like: own, by: way).first, look != done else { break }
            change(.look(look))
            done = look
        }
        placed[follower.window.id] = other
        return true
    }

    /// Espera o que falta seguir (para os testes).
    func settled() async {
        while let rest { await rest.value }
    }

    /// Estes cortes foram feitos com o gantry inclinado, e o IsiX não os corrigiu: o MPR deles sai torto.
    static func isTilted(_ viewer: IsiXViewer) -> Bool { SlicePlanes.volume(of: viewer)?.isStraight == false }

    private func pose(_ side: Side) -> PlanePose? {
        let screen = desk?.screen(of: side.place)
        sizes[side.window.id] = screen?.window
        var pose = Self.pose(side.window, widths: screen?.widths ?? [])
        pose?.slab = screen?.slab
        return pose
    }

    /// Como está um MPR, com quadros destas larguras. `nil` se ele ainda está abrindo ou se não é o que gira os três planos juntos (o ortogonal e o curvo não giram).
    static func pose(_ window: IsiXMPRWindow, widths: [Double] = []) -> PlanePose? {
        guard let shown = try? window.snapshot(), shown.kind == .oblique, let cross = shown.cross, shown.planes.count == 3 else { return nil }
        // A imagem que o IsiX faz de cada plano ocupa o quadro inteiro.
        let scales = zip(shown.planes, widths).map { plane, width in width > 0 ? Double(plane.geometry.columns) * plane.geometry.columnSpacing / width : 0 }
        return PlanePose(cross: Vec3(cross), rows: shown.planes.map { Vec3($0.geometry.rowDirection) },
                         columns: shown.planes.map { Vec3($0.geometry.columnDirection) }, scales: scales)
    }

    private static func vector(_ v: Vec3) -> IsiXVector3 { IsiXVector3(x: v.x, y: v.y, z: v.z) }

    // MARK: o volume de uma série aberta

    /// A série de uma janela, reduzida para o encaixe. `nil` se ela não é um volume.
    static func volume(of viewer: IsiXViewer) async -> CoarseVolume? {
        guard let volume = SlicePlanes.volume(of: viewer), let corner = try? viewer.geometry(slice: volume.slices[0]),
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
