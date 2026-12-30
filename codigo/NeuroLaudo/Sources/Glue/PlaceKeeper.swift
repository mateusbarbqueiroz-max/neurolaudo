//  NeuroLaudo — a série nova de uma janela abre no lugar do paciente em que a anterior estava.
//
//  Ao trocar a série de uma janela, o IsiX escolhe o corte pela posição que guardou no banco de dados, e ela só serve para cortes
//  paralelos: na lombar com o axial em blocos, um por disco, trocar o T2 pelo T1 mudava de disco.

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

    private struct Window {
        var place: SeriesPlace
        var slice: Int
        var spot: Spot
        /// O último aviso levou a janela de um salto ao primeiro corte: onde ela estava. É assim que o IsiX começa a trocar a série.
        var before: Spot?
        /// A série está sendo trocada: os avisos já não são da anterior.
        var isChanging = false
    }

    private var windows: [IsiXViewerID: Window] = [:]
    private let place: @MainActor (IsiXViewer) -> SeriesPlace?
    /// O sistema de coordenadas de uma série (0020,0052).
    private let frame: @MainActor (_ series: String) -> String?

    init(place: @escaping @MainActor (IsiXViewer) -> SeriesPlace?, frame: @escaping @MainActor (_ series: String) -> String?) {
        self.place = place
        self.frame = frame
    }

    func closed(_ id: IsiXViewerID) { windows[id] = nil }

    /// Uma janela mudou de corte. Vem a cada passo da roda do mouse: só lê a posição desse corte.
    func moved(_ viewer: IsiXViewer, to slice: Int) {
        guard let window = windows[viewer.id], !window.isChanging else { return }
        if slice == 0, place(viewer) != window.place {
            windows[viewer.id]?.isChanging = true
            return
        }
        guard let spot = Spot(viewer, slice) else { return }
        // Antes do salto, o IsiX avisa de novo do corte em que está: quem rolou até o primeiro corte fica nele.
        windows[viewer.id] = Window(place: window.place, slice: slice, spot: spot, before: slice == 0 && window.slice > 0 ? window.spot : nil)
    }

    /// Uma janela carregou uma série. Verdadeiro se ela ficou no lugar do paciente em que a anterior estava. `isPlaced`: o corte dela já
    /// foi escolhido.
    func opened(_ viewer: IsiXViewer, _ new: SeriesPlace, isPlaced: Bool = false) -> Bool {
        let old = windows[viewer.id]
        windows[viewer.id] = nil
        guard let slice = try? viewer.currentPosition().slice, let spot = Spot(viewer, slice) else { return false }
        windows[viewer.id] = Window(place: new, slice: slice, spot: spot)
        guard !isPlaced, let old, old.place != new, old.place.study == new.study, frame(old.place.series) == frame(new.series) else { return false }
        let wanted = old.before ?? old.spot
        if spot.shows(wanted) { return true }
        guard let target = SlicePlanes(of: viewer)?.slice(through: wanted.center, like: wanted.normal) else { return false }
        if target != slice, (try? viewer.setCurrentSlice(target)) != nil, let there = Spot(viewer, target) {
            windows[viewer.id] = Window(place: new, slice: target, spot: there)
            PluginLog.note("série trocada no mesmo lugar: corte \(target + 1), e não \(slice + 1)")
        }
        return true
    }
}
