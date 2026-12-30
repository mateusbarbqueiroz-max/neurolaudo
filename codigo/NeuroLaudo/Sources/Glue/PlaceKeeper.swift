//  NeuroLaudo — a série que entra em uma janela abre onde se estava naquele plano do paciente.
//
//  O IsiX escolhe o corte pela posição guardada no banco de dados, que só serve para cortes paralelos: na lombar com o axial em blocos,
//  um por disco, trocar o T2 pelo T1 mudava de disco. E um axial aberto na janela de um sagital começava do primeiro corte e levava os
//  outros axiais junto.

import Foundation
import IsiXPluginKit

extension SlicePlanes {
    /// `nil` se a série tem um corte só ou se o IsiX não sabe onde eles estão.
    @MainActor init?(of viewer: IsiXViewer) {
        guard let count = try? viewer.series().sliceCount, count > 1 else { return nil }
        self.init(centers: [], normals: [])
        for slice in 0..<count {
            guard let spot = PlaceKeeper.Spot(viewer, slice) else { return nil }
            centers.append(spot.center)
            normals.append(spot.normal)
        }
    }
}

@MainActor final class PlaceKeeper {
    /// Um corte no paciente: o meio da imagem e a normal.
    struct Spot {
        var center: Vec3
        var normal: Vec3
        var thickness: Double

        @MainActor init?(_ viewer: IsiXViewer, _ slice: Int) {
            guard let g = try? viewer.geometry(slice: slice) else { return nil }
            center = Vec3(g.patientPoint(of: IsiXPixelPoint(x: Double(g.columns) / 2, y: Double(g.rows) / 2)))
            normal = Vec3(g.rowDirection).cross(Vec3(g.columnDirection))
            thickness = g.sliceThickness
        }

        /// Já é o corte de `other`, a menos da distância entre os cortes.
        func shows(_ other: Spot) -> Bool {
            abs((other.center - center).dot(normal)) <= max(1, thickness / 2) && SlicePlanes.tilt(normal, other.normal) < 2
        }
    }

    /// Onde se esteve, e em que série.
    private struct Mark {
        var series: String
        var spot: Spot
    }

    private struct Window {
        var place: SeriesPlace
        var slice: Int
        var spot: Spot
        /// O último aviso levou a janela de um salto ao primeiro corte: onde ela estava. É assim que o IsiX começa a trocar a série.
        var before: Spot?
        /// Cresce a cada mudança de corte: a maior é a da janela em que se mexeu por último.
        var turn: Int
        /// As imagens não formam uma pilha de cortes (`isScattered`): nenhuma diz onde se lia.
        var isScattered = false
    }

    /// Uma troca que passa disto não se completou: as outras janelas não ficam à espera dela.
    private static let changeSeconds: TimeInterval = 10

    private var windows: [IsiXViewerID: Window] = [:]
    /// As janelas que estão abrindo ou trocando de série, e desde quando.
    private var changing: [IsiXViewerID: Date] = [:]
    /// Por exame, o último lugar de cada série que saiu da tela, do mais recente ao mais antigo.
    private var trail: [String: [Mark]] = [:]
    private var turn = 0

    private let viewer: @MainActor (IsiXViewerID) -> IsiXViewer?
    private let place: @MainActor (IsiXViewer) -> SeriesPlace?
    /// O sistema de coordenadas de uma série (0020,0052).
    var frame: @MainActor (_ series: String) -> String?
    private let now: @MainActor () -> Date

    init(viewer: @escaping @MainActor (IsiXViewerID) -> IsiXViewer?, place: @escaping @MainActor (IsiXViewer) -> SeriesPlace?,
         frame: @escaping @MainActor (_ series: String) -> String?, now: @escaping @MainActor () -> Date) {
        self.viewer = viewer
        self.place = place
        self.frame = frame
        self.now = now
    }

    private var isChanging: Bool {
        let time = now()
        return changing.values.contains { time.timeIntervalSince($0) < Self.changeSeconds }
    }

    func closed(_ id: IsiXViewerID) {
        changing[id] = nil
        if let window = windows.removeValue(forKey: id) { remember(window.spot, of: window) }
    }

    /// O exame foi arrumado: estas janelas estão onde a leitura começa.
    func settle(_ viewers: [IsiXViewer]) {
        for viewer in viewers {
            changing[viewer.id] = nil
            if let place = place(viewer) { register(viewer, place) }
        }
    }

    private func register(_ viewer: IsiXViewer, _ place: SeriesPlace) {
        windows[viewer.id] = (try? viewer.currentPosition().slice).flatMap { slice in
            Spot(viewer, slice).map { Window(place: place, slice: slice, spot: $0, turn: turn, isScattered: Self.isScattered(viewer)) }
        }
    }

    /// Um MIP que gira em torno de um ponto, ou um localizador em três planos. Os blocos de uma lombar diferem bem menos que 60 graus.
    private static func isScattered(_ viewer: IsiXViewer) -> Bool {
        guard let count = try? viewer.series().sliceCount, count > 2, let first = Spot(viewer, 0) else { return false }
        return [count / 4, count / 2, count - 1].contains { index in
            guard let other = Spot(viewer, index) else { return false }
            let tilt = SlicePlanes.tilt(other.normal, first.normal)
            return tilt > 60 || tilt > 1 && (other.center - first.center).length < 5
        }
    }

    /// O exame saiu da tela.
    func left(_ study: String) { trail[study] = nil }

    /// Uma janela mudou de corte. Vem a cada passo da roda do mouse: só lê a posição desse corte.
    func moved(_ viewer: IsiXViewer, to slice: Int) {
        guard changing[viewer.id] == nil else { return }
        guard var window = windows[viewer.id], place(viewer) == window.place else {
            changing[viewer.id] = now()
            return
        }
        // Uma janela que abre leva as outras ao corte que o IsiX escolheu, e ele ainda pode estar errado.
        guard !isChanging, let spot = Spot(viewer, slice) else { return }
        turn += 1
        PluginLog.note("DIAG anotou \(slice + 1) \(String(describing: viewer.id).suffix(4))")
        // Antes do salto, o IsiX avisa de novo do corte em que está: quem rolou até o primeiro corte fica nele.
        window.before = slice == 0 && window.slice > 0 ? window.spot : nil
        (window.slice, window.spot, window.turn) = (slice, spot, turn)
        windows[viewer.id] = window
    }

    /// Uma janela carregou uma série. Verdadeiro se ela ficou onde se estava naquele plano. `isPlaced`: o corte dela já foi escolhido.
    func opened(_ viewer: IsiXViewer, _ new: SeriesPlace, isPlaced: Bool = false) -> Bool {
        let old = windows.removeValue(forKey: viewer.id)
        PluginLog.note("DIAG abriu \(String(describing: viewer.id).suffix(4)) \((try? viewer.series().seriesDescription) ?? "?") no \(((try? viewer.currentPosition().slice) ?? -9) + 1), antes \(old.map { "\($0.slice + 1) x \(Int($0.spot.center.x * 10)) salto \($0.before.map { "\(Int($0.center.x * 10))" } ?? "não") espalhada \($0.isScattered)" } ?? "nada"), posto \(isPlaced), trilha \((trail[new.study] ?? []).map { "\(Int($0.spot.center.x * 10))/\(Int($0.spot.center.z * 10))" })")
        changing[viewer.id] = nil
        let others = windows.filter { $0.value.place.study == new.study && !$0.value.isScattered }.sorted { $0.value.turn > $1.value.turn }.map { id, window in
            Mark(series: window.place.series, spot: (changing[id] == nil ? nil : window.before) ?? window.spot)
        }
        register(viewer, new)
        defer { refresh() }
        guard old?.place != new else { return false }
        if let old { remember(old.before ?? old.spot, of: old) }
        guard !isPlaced, let here = windows[viewer.id], !here.isScattered else { return false }

        var wanted = others + (trail[new.study] ?? [])
        if let old, old.place.study == new.study, !old.isScattered { wanted.insert(Mark(series: old.place.series, spot: old.before ?? old.spot), at: 0) }
        var planes: SlicePlanes?
        for mark in wanted where frame(mark.series) == frame(new.series) {
            if here.spot.shows(mark.spot) { return true }
            planes = planes ?? SlicePlanes(of: viewer)
            guard let target = planes?.slice(through: mark.spot.center, like: mark.spot.normal) else { continue }
            if target != here.slice, (try? viewer.setCurrentSlice(target)) != nil {
                register(viewer, new)
                PluginLog.note("série aberta no mesmo lugar: corte \(target + 1), e não \(here.slice + 1)")
            }
            return true
        }
        return false
    }

    private func remember(_ spot: Spot, of window: Window) {
        guard !window.isScattered else { return }
        let place = window.place
        trail[place.study] = [Mark(series: place.series, spot: spot)] + (trail[place.study] ?? []).filter { $0.series != place.series }.prefix(20)
    }

    /// Terminada a última troca, cada janela está onde vai ficar.
    private func refresh() {
        guard !isChanging else { return }
        for (id, var window) in windows {
            guard let viewer = viewer(id), place(viewer) == window.place, let slice = try? viewer.currentPosition().slice, slice != window.slice,
                  let spot = Spot(viewer, slice) else { continue }
            (window.slice, window.spot, window.before) = (slice, spot, nil)
            windows[id] = window
        }
    }
}
