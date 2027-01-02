//  NeuroLaudo — Y: o MPR no ponto em que está o ponteiro e, de volta às séries, o ponto em que a cruz ficou.
//
//  A lesão se acha em uma série de cortes grossos e se vê nos três planos em uma de cortes finos do mesmo exame, com as mesmas coordenadas.

#if canImport(AppKit)
import AppKit
#endif
import Foundation
import IsiXPluginKit

extension NeuroLaudoPlugin {
    /// O que se quer ver nos três planos.
    private struct Spot {
        var viewer: IsiXViewer
        var place: SeriesPlace
        var point: Vec3
        /// Falso se o ponteiro não estava em nenhuma imagem: vale o meio do corte da série ativa.
        var isPointed: Bool
    }

    /// Abre o MPR com a cruz no ponto apontado. Com um MPR na frente, volta às séries, a não ser que se aponte outro ponto de uma delas, à vista
    /// ao lado dele.
    func showPlanes(_ viewer: IsiXViewer?, _ window: NSWindow?) throws {
        guard let front = viewer, front.isOpen, let desk else { throw PluginFailure("Abra uma série do exame e repita o comando.") }
        planesTask?.cancel()
        // Ao lado de uma série do anterior, o MPR está à vista mesmo que a janela da vez seja a dela.
        let isInPlanes = desk.isReconstructionInFront || planes.map { $0.prior.slices != nil && desk.showsPlanes(of: $0.current.place) } == true
        if isInPlanes, desk.pointed == nil { return leavePlanes(front, window) }
        guard let spot = spot(front) else { throw PluginFailure("O IsiX não informou onde fica esta imagem.") }
        if isInPlanes, let last = planesSpot, last.place == spot.place, (last.point - spot.point).length < 0.1 { return leavePlanes(front, window) }
        planesSpot = (spot.place, spot.point)
        planesTask = Task { @MainActor [weak self] in
            do {
                try await self?.showPlanes(at: spot, window)
            } catch where !(error is CancellationError) {
                PluginLog.note("\(Palette.planes): não deu. \(Self.describe(error))")
                self?.presenter?.show(.problem("MPR", Self.describe(error)), in: window)
            } catch {}
        }
    }

    private func spot(_ front: IsiXViewer) -> Spot? {
        if let pointed = desk?.pointed, let viewer = openViewers.first(where: { place(of: $0) == pointed.place }),
           let image = try? pointed.slice.map({ try viewer.geometry(slice: $0) }) ?? viewer.geometry(),
           (-0.5...Double(image.columns) - 0.5).contains(pointed.pixel.x), (-0.5...Double(image.rows) - 0.5).contains(pointed.pixel.y) {
            return Spot(viewer: viewer, place: pointed.place, point: Vec3(image.patientPoint(of: pointed.pixel)), isPointed: true)
        }
        guard let place = place(of: front), let image = try? front.geometry() else { return nil }
        let middle = IsiXPixelPoint(x: Double(image.columns - 1) / 2, y: Double(image.rows - 1) / 2)
        return Spot(viewer: front, place: place, point: Vec3(image.patientPoint(of: middle)), isPointed: false)
    }

    private func showPlanes(at spot: Spot, _ window: NSWindow?) async throws {
        let text = spot.isPointed ? "com a cruz no ponto apontado" : "com a cruz no meio do corte, porque o ponteiro não estava em uma imagem"
        func together(_ planes: PairedPlanes, _ pair: ShownPair) {
            tell(MeasureOutcome(title: planes.prior.slices == nil ? "MPR dos dois exames" : "MPR e o exame anterior", text: "No mesmo ponto, \(text). Y volta às séries.",
                                copyText: ""), about: pair.current.study)
        }
        if let pair = pairShown, let planes, planes.prior.slices != nil, planes.prior.place == spot.place,
           desk?.showsPlanes(of: planes.current.place) == true || planes.arrange() {
            planes.compare(at: spot.point)
            return together(planes, pair)
        }
        let source = try await volume(at: spot, window), name = HeaderReader.name(of: source, database: try? context?.database())
        guard let place = place(of: source) else { throw CancellationError() }
        // Os MPR da comparação continuam abertos atrás das séries.
        if let pair = pairShown, let planes, let opened = planes.side(of: place)?.window, planes.arrange() {
            try? opened.moveCross(to: Self.vector(spot.point))
            return together(planes, pair)
        }
        desk?.closeLostPlanes(of: nil)
        await closeUncorrected(source, place)
        guard desk?.showPlanes(of: place, from: spot.place) == true, let opened = await planesWindow(of: source) else {
            throw PluginFailure("O IsiX não abriu o MPR de «\(name)».")
        }
        guard !PairedPlanes.isTilted(source) else {
            desk?.showSeries([spot.place])
            desk?.closePlanes(of: place)
            throw PluginFailure(Self.tilted)
        }
        planesOrigins[opened.id] = spot.place
        // Logo que abre, o IsiX ainda pode não ter as câmeras prontas.
        var tries = autoOpenTiming.window > 0 ? 20 : 1
        while (try? opened.moveCross(to: Self.vector(spot.point))) == nil {
            tries -= 1
            guard tries > 0 else { throw PluginFailure("O MPR abriu, mas não consegui levar a cruz ao ponto apontado.") }
            try await Task.sleep(nanoseconds: 100_000_000)
        }
        let miss = (try? opened.snapshot())?.cross.map { (Vec3($0) - spot.point).length }
        PluginLog.note("MPR com a cruz a \(miss.map(Fmt.mm) ?? "?") do ponto \(spot.isPointed ? "apontado" : "do meio do corte")")
        // Com a comparação na tela, entra também o do outro exame.
        if let pair = pairShown, joinPlanes(pair, from: source) { return }
        let isOther = source.id != spot.viewer.id
        tell(MeasureOutcome(title: "MPR", text: "«\(name)», \(text)." + (isOther ? " A série apontada tem cortes grossos." : "") + " Y volta às séries.", copyText: ""),
             about: place.study)
    }

    /// O MPR que esta série já tinha, aberto pelo IsiX sem corrigir a inclinação do gantry, continuaria torto depois da correção, e com a marca
    /// de corrigido: fecha antes de se pedir outro.
    func closeUncorrected(_ viewer: IsiXViewer, _ place: SeriesPlace) async {
        guard PairedPlanes.isTilted(viewer), ((try? context?.mprWindows()) ?? []).contains(where: { (try? $0.snapshot().source) == viewer.id }) else { return }
        desk?.closePlanes(of: place)
        if autoOpenTiming.window > 0 { try? await Task.sleep(nanoseconds: 200_000_000) }
    }

    // MARK: de que série

    private static let tilted = "Sem corrigir a inclinação do gantry, os planos saem distorcidos, e por isso o MPR não ficou aberto. Aperte Y de novo "
        + "e responda «Sim» ao IsiX. Se ele não perguntar: Ajustes… > 3D, «Inclinação do gantry»."
    private static let noVolume = "Nenhuma série deste exame tem cortes finos o bastante para o MPR (até 2,5 mm, sem intervalo) neste ponto."

    /// A janela de que o MPR sai: a apontada ou, se os cortes dela são grossos, a da melhor série de cortes finos do exame, que abre se ainda não está
    /// na tela.
    private func volume(at spot: Spot, _ window: NSWindow?) async throws -> IsiXViewer {
        await loaded(spot.place, in: spot.viewer)
        if Self.isVolume(spot.viewer, around: nil) { return spot.viewer }
        guard let context, let autoOpen, let desk else { throw CancellationError() }
        let database = try context.database(), study = spot.place.study
        let series = HeaderReader.measured(try HeaderReader.series(inStudy: study, database: database), database: database)
        guard let pointed = series.first(where: { $0.uid == spot.place.series }) else { throw PluginFailure(Self.noVolume) }
        for one in VolumeChoice.candidates(for: pointed, at: spot.point.z, among: series) {
            let place = SeriesPlace(study: study, series: one.uid), shown = openViewers.first { self.place(of: $0) == place }
            if shown == nil {
                presenter?.show(MeasureOutcome(title: "MPR", text: "Abrindo «\(one.description)»: a série apontada tem cortes grossos.", copyText: ""), in: window)
            }
            let viewer = try shown ?? desk.opening(behind: spot.place) { try autoOpen.quietly { try SeriesParts.open(one.uid, database: database) } }
            await loaded(place, in: viewer)
            try Task.checkCancellation()
            if viewer.isOpen, Self.isVolume(viewer, around: spot.point) { return viewer }
            if shown == nil { desk.close(place) }
        }
        throw PluginFailure(Self.noVolume)
    }

    /// Espera a série terminar de carregar: antes disso, o IsiX não abre o MPR dela.
    private func loaded(_ place: SeriesPlace, in viewer: IsiXViewer) async {
        guard autoOpenTiming.window > 0 else { return }
        for _ in 0..<150 {
            guard !Task.isCancelled, viewer.isOpen, !memory.shows(place, in: viewer.id) else { return }
            try? await Task.sleep(nanoseconds: 100_000_000)
        }
    }

    /// A série desta janela é um volume de cortes finos e, se `point` é dado, ele está dentro dela.
    private static func isVolume(_ viewer: IsiXViewer, around point: Vec3?) -> Bool {
        guard SlicePlanes.volume(of: viewer) != nil else { return false }
        guard let point else { return true }
        guard let planes = SlicePlanes(of: viewer), let direction = planes.direction, let slice = planes.slice(through: point, like: direction),
              let near = try? viewer.geometry(slice: slice),
              abs((point - planes.centers[slice]).dot(planes.normals[slice])) <= SlicePlanes.thinMM else { return false }
        let pixel = near.pixelPoint(of: vector(point))
        return (0...Double(near.columns)).contains(pixel.x) && (0...Double(near.rows)).contains(pixel.y)
    }

    // MARK: de volta

    /// As séries voltam para a frente do MPR, que continua aberto atrás delas, e todas mostram o ponto em que a cruz ficou.
    private func leavePlanes(_ front: IsiXViewer, _ window: NSWindow?) {
        if let planes, planes.quietly({ leave(planes, front) }) { return }
        let (source, opened) = underCross(front)
        guard let desk, let own = place(of: source) else { return }
        if let cross = opened.flatMap({ try? $0.snapshot() })?.cross {
            let frame = frameOfReference(own)
            for viewer in openViewers where viewer.id != source.id {
                guard let place = place(of: viewer), place.study == own.study, frameOfReference(place) == frame else { continue }
                Self.go(viewer, to: Vec3(cross))
            }
        }
        let origin = opened.flatMap { planesOrigins[$0.id] }.flatMap { place in openViewers.contains { self.place(of: $0) == place } ? place : nil }
        desk.showSeries([origin ?? own])
        tell(MeasureOutcome(title: "Séries", text: "No ponto em que a cruz ficou. Y volta ao MPR.", copyText: ""), about: own.study)
    }

    /// As séries dos dois exames, cada uma no ponto que o MPR dela mostra. Falso se o MPR na frente não é do par.
    private func leave(_ planes: PairedPlanes, _ front: IsiXViewer) -> Bool {
        // Antes de mexer nas séries: travadas, uma leva a outra.
        let points = [planes.cross(of: planes.current), planes.cross(of: planes.prior)], opened = underCross(front).planes
        guard let pair = pairShown, opened.map({ planes.contains($0.id) }) ?? true, let current = openViewers.first(where: { $0.id == pair.viewer }),
              let prior = openViewers.first(where: { $0.id == pair.priorViewer }) else { return false }
        let slices = zip(points, [current, prior]).compactMap { point, viewer in point.flatMap { Self.go(viewer, to: $0) } }
        if slices.count == 2 { _ = desk?.keepTogether(pair.current, at: slices[0], with: pair.prior, at: slices[1]) }
        desk?.showSeries([pair.current, pair.prior])
        tell(MeasureOutcome(title: "Os dois exames", text: "No ponto em que a cruz ficou. Y volta a\(planes.prior.slices == nil ? "os" : "o") MPR, e U, ao exame inteiro.",
                            copyText: ""), about: pair.current.study)
        return true
    }

    /// Leva uma janela ao corte que passa por este ponto. `nil` se nenhum passa perto.
    @discardableResult private static func go(_ viewer: IsiXViewer, to point: Vec3) -> Int? {
        guard let planes = SlicePlanes(of: viewer), let direction = planes.direction, let slice = planes.slice(through: point, like: direction) else { return nil }
        try? viewer.setCurrentSlice(slice)
        return slice
    }

    private func frameOfReference(_ place: SeriesPlace) -> String? {
        (try? context?.database()).flatMap { HeaderReader.header(ofSeries: place.series, database: $0) }?.frameOfReference
    }

    private var openViewers: [IsiXViewer] { ((try? context?.openViewers()) ?? []).filter { !closingViewers.contains($0.id) } }

    private static func vector(_ v: Vec3) -> IsiXVector3 { IsiXVector3(x: v.x, y: v.y, z: v.z) }
}
