//  NeuroLaudo — o MPR do exame anterior ao lado do MPR do atual, os dois sempre no mesmo ponto da cabeça, com a mesma inclinação, o mesmo
//  tamanho e a mesma espessura.
//
//  A posição em milímetros de um exame não vale no outro: os dois volumes são encaixados pela imagem (`Core/RigidMatch.swift`), uma vez.
//  Depois disso, mexer em um dos MPR leva o outro junto. Se o anterior só tem cortes grossos, no lugar do MPR dele fica a série (`ThickSlices`).

import Foundation
import IsiXPluginKit

@MainActor final class PairedPlanes {
    /// O MPR de um exame e a série de que foi feito ou, sem MPR, a própria série.
    @MainActor struct Side {
        let window: IsiXMPRWindow?
        let slices: ThickSlices?
        let place: SeriesPlace
        let id: UUID

        init(window: IsiXMPRWindow, place: SeriesPlace) {
            (self.window, slices, self.place, id) = (window, nil, place, window.id)
        }

        init(slices: ThickSlices, place: SeriesPlace) {
            (window, self.slices, self.place, id) = (nil, slices, place, slices.id)
        }
    }

    let current: Side
    private(set) var prior: Side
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
    /// O par está sendo desfeito: o que se mexer daqui em diante não leva o outro.
    private var isStopped = false
    /// Como o MPR estava antes de se inclinar como os cortes do anterior.
    private var before: PlanePose?
    /// O plano que o complemento pôs para encher a janela do MPR, o que a enchia antes e por quanto a imagem foi ampliada.
    private var filled: (plane: Int, before: Int?, zoom: Double)?
    private weak var desk: DeskManaging?

    init(current: Side, prior: Side, move: RigidMove, desk: DeskManaging?) {
        self.current = current
        self.prior = prior
        self.move = move
        self.desk = desk
        before = prior.slices == nil ? nil : pose(current)
    }

    deinit { rest?.cancel() }

    func contains(_ id: UUID) -> Bool { id == current.id || id == prior.id }

    /// O MPR feito desta série, ou ela mesma.
    func side(of place: SeriesPlace) -> Side? { [current, prior].first { $0.place == place } }

    /// O ponto que um dos lados mostra, no exame dele.
    func cross(of side: Side) -> Vec3? { side.slices?.pose?.cross ?? side.window.flatMap { try? $0.snapshot() }?.cross.map { Vec3($0) } }

    /// Põe os dois lados um ao lado do outro, na frente das séries. Falso se um deles não está mais aberto.
    @discardableResult func arrange() -> Bool {
        guard prior.slices != nil else { return desk?.pairPlanes(current.place, with: prior.place) == true }
        return desk?.pairPlanes(current.place, withSeries: prior.place) { [weak self] in self?.resize() } == true
    }

    // MARK: um segue o outro

    /// Um dos MPR se mexeu. Enquanto o usuário arrasta a cruz, o IsiX avisa a cada instante, e mover o outro MPR custa redesenhar os três
    /// planos dele: entre uma vez e a seguinte o IsiX fica livre pelo mesmo tempo que isso levou.
    func changed(_ id: UUID) {
        guard contains(id), !isStopped else { return }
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

    /// Uma janela de série foi a outro corte. Atrás das séries, o MPR não a acompanha: redesenhá-lo atrasaria a roda do mouse.
    func scrolled(_ viewer: IsiXViewerID) {
        guard let slices = prior.slices, slices.viewer.id == viewer, desk?.showsPlanes(of: current.place) != false else { return }
        changed(slices.id)
    }

    /// Faz `work` sem que um lado siga o outro: as janelas se mexem por outro motivo.
    func quietly<T>(_ work: () -> T) -> T {
        let was = isStopped
        isStopped = true
        defer { isStopped = was }
        return work()
    }

    private func follow() {
        let moved = [current, prior].filter { waiting.contains($0.id) }
        waiting = []
        for side in moved {
            let id = side.id, before = sizes[id]
            guard let pose = pose(side) else { continue }
            let put = placed[id]
            if let put, put.isSame(as: pose) { continue }
            // A janela mudou de tamanho, e a imagem com ela: isso não é o zoom de quem lê, e quem se acerta é ela.
            let isResized = before != nil && before != sizes[id] && put?.isSamePlace(as: pose) == true
            bring(to: isResized ? (id == current.id ? prior : current).id : id)
            return
        }
    }

    /// Para o registro: se os dois ficaram juntos.
    private func report(_ seconds: Double) {
        guard hasMoved else { return }
        hasMoved = false
        guard let link, let own = pose(current), let other = pose(prior), let gap = link.gap(of: other, to: own, by: move) else { return }
        guard prior.slices == nil else {
            let sizes = [own.alone.map { own.scales[$0] }, desk?.scale(of: prior.place)].map { $0.map { Fmt.number($0, decimals: 3) } ?? "?" }
            return PluginLog.note("MPR e série do exame anterior a \(Fmt.mm(gap.mm)) e \(Fmt.number(gap.degrees, decimals: 1)) graus um do outro, em "
                + "\(Int(seconds * 1000)) ms; corte \(((try? prior.slices?.viewer.currentPosition().slice) ?? -1) + 1); \(sizes[0]) e \(sizes[1]) mm por ponto")
        }
        PluginLog.note("MPR dos dois exames a \(Fmt.mm(gap.mm)) e \(Fmt.number(gap.degrees, decimals: 1)) graus um do outro, em \(Int(seconds * 1000)) ms; "
            + (link.looks(of: other, like: own, by: move).isEmpty ? "imagens iguais" : "imagens viradas ou de outro tamanho"))
    }

    /// Deixa o outro lado como este. Falso se o IsiX não o moveu.
    @discardableResult
    func bring(to id: UUID) -> Bool {
        let isCurrent = id == current.id, way = isCurrent ? move : move.inverse
        let leader = isCurrent ? current : prior, follower = isCurrent ? prior : current
        guard let own = pose(leader), let other = pose(follower) else { return false }
        if link == nil {
            let first = PlaneLink(other, to: own, by: way)
            link = isCurrent ? first : first?.reversed
        }
        guard let link = isCurrent ? link : link?.reversed else { return false }
        // O IsiX pode avisar mais de uma vez do mesmo corte.
        placed[id] = leader.slices == nil ? nil : own
        slabs[id] = nil
        if let slices = follower.slices {
            // Antes de ela andar: o IsiX avisa na hora, e o aviso do que o complemento fez não conta.
            placed[follower.id] = slices.aim(at: way.apply(own.cross))
            slices.show()
            hasMoved = true
            return true
        }
        return lead(follower, from: other, to: own, by: way, link)
    }

    /// Leva a cruz e os planos deste MPR, que está em `start`, aos cortes que `own` mostra. Falso se o IsiX não o moveu.
    private func lead(_ follower: Side, from start: PlanePose, to own: PlanePose, by way: RigidMove, _ link: PlaneLink) -> Bool {
        guard let window = follower.window else { return false }
        var other = start
        if let order = link.order(for: other, toFollow: own, by: way) {
            do {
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
        if let slab = own.slab, let before = other.slab, slab != before, slab.mode != 0, before.mode != 0, slab != slabs[follower.id] {
            slabs[follower.id] = slab
            change(.slab(slab))
        }
        // Um duplo clique encheu a janela com um plano ou trouxe os três de volta.
        let alone = own.scales.isEmpty ? other.alone : link.alone(like: own)
        for wanted in Self.fills(from: other.alone, to: alone) { change(wanted) }
        // Um quadro por vez: com o zoom dos três ligado no IsiX, ampliar um amplia os outros.
        var done: PlaneLook?
        for _ in 0..<4 {
            guard let look = link.looks(of: other, like: own, by: way).first, look != done else { break }
            change(.look(look))
            done = look
        }
        placed[follower.id] = other
        return true
    }

    // MARK: ao lado de uma série

    /// Leva a série ao ponto da cruz, e o MPR ao plano dela.
    func join() {
        guard let slices = prior.slices else { return }
        slices.show()
        bring(to: slices.id)
        fill()
    }

    /// Com os três planos à vista, o que mostra o corte da série pode ser um dos pequenos: ele enche a janela, com a imagem do tamanho da dela.
    private func fill() {
        guard let slices = prior.slices, let plane = link?.reversed.match(of: slices.plane) else { return }
        if filled?.plane != plane {
            unfill()
            let alone = pose(current)?.alone
            show(plane)
            filled = (plane, alone, 1)
        }
        resize()
    }

    /// Antes de desfazer o par ou de encher a janela com outro plano: a imagem volta ao tamanho que tinha, e os outros planos voltam, a não ser que
    /// o usuário já os tenha trazido.
    private func unfill() {
        guard let last = filled else { return }
        filled = nil
        guard let now = pose(current), now.scales.count == 3, now.scales[last.plane] > 0 else { return }
        if last.zoom != 1 { desk?.changePlanes(of: current.place, .look(PlaneLook(plane: last.plane, degrees: 0, zoom: 1 / last.zoom))) }
        if now.alone == last.plane { show(last.before) }
        placed[current.id] = pose(current)
    }

    /// Só este plano à vista; com `nil`, os três.
    private func show(_ plane: Int?) {
        for change in Self.fills(from: pose(current)?.alone, to: plane) { desk?.changePlanes(of: current.place, change) }
    }

    /// O que pedir para trocar o plano que enche a janela.
    private static func fills(from now: Int?, to wanted: Int?) -> [PlanesChange] {
        now == wanted ? [] : [now, wanted].compactMap { $0 }.map { .fill($0) }
    }

    /// A imagem do MPR do tamanho da imagem da série. O IsiX muda o das duas com o das janelas, às vezes só ao desenhar.
    private func resize() {
        guard let last = filled, !isStopped, let wanted = desk?.scale(of: prior.place), wanted > 0, let now = pose(current), now.alone == last.plane else { return }
        let zoom = now.scales[last.plane] / wanted
        if abs(zoom - 1) > PlaneLink.sameSize {
            desk?.changePlanes(of: current.place, .look(PlaneLook(plane: last.plane, degrees: 0, zoom: zoom)))
            filled?.zoom = last.zoom * zoom
        }
        placed[current.id] = pose(current)
    }

    /// Compara este ponto da série do anterior: o MPR vai ao mesmo ponto da cabeça.
    func compare(at point: Vec3) {
        guard let slices = prior.slices else { return }
        slices.aim(at: point)
        slices.show()
        bring(to: slices.id)
    }

    /// A janela do anterior passou a mostrar outra série dele: o encaixe é o mesmo, e ela vai ao mesmo ponto. Falso se não é uma pilha de cortes.
    func reslice(_ viewer: IsiXViewer, _ place: SeriesPlace) -> Bool {
        guard let point = cross(of: current), let slices = ThickSlices(of: viewer, at: move.apply(point)) else { return false }
        prior = Side(slices: slices, place: place)
        return true
    }

    /// Antes de desfazer o par. O MPR volta à inclinação que tinha, no ponto em que está; ao lado de outro MPR, fica como está.
    func stop() {
        isStopped = true
        rest?.cancel()
        unfill()
        guard var wanted = before, let now = pose(current) else { return }
        let still = RigidMove.shift(now.cross, to: now.cross)
        (wanted.cross, wanted.scales, wanted.slab) = (now.cross, [], nil)
        if let link = PlaneLink(now, to: wanted, by: still) { _ = lead(current, from: now, to: wanted, by: still, link) }
    }

    /// Espera o que falta seguir (para os testes).
    func settled() async {
        while let rest { await rest.value }
    }

    /// Estes cortes foram feitos com o gantry inclinado, e o IsiX não os corrigiu: o MPR deles sai torto.
    static func isTilted(_ viewer: IsiXViewer) -> Bool { SlicePlanes.volume(of: viewer)?.isStraight == false }

    private func pose(_ side: Side) -> PlanePose? {
        guard let window = side.window else { return side.slices?.pose }
        let screen = desk?.screen(of: side.place)
        sizes[side.id] = screen?.window
        var pose = Self.pose(window, widths: screen?.widths ?? [])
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

    /// A série de uma janela, reduzida para o encaixe. `nil` se ela não é um volume. `isThick`: cortes grossos, que dizem onde a cabeça está mas
    /// não dão um MPR, também servem.
    static func volume(of viewer: IsiXViewer, isThick: Bool = false) async -> CoarseVolume? {
        guard let volume = SlicePlanes.volume(of: viewer, upTo: isThick ? SlicePlanes.thickMM : SlicePlanes.thinMM), let corner = try? viewer.geometry(slice: volume.slices[0]),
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
