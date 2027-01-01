//  NeuroLaudo — os níveis da coluna na tela: os cliques nos discos, no sagital, e o nível escrito em cada janela do exame.
//
//  Os nomes são desenhados por cima da imagem. Não são marcas do IsiX: não ficam no exame nem atrapalham as medidas. Valem enquanto o
//  IsiX está aberto. O que vale para uma janela de série vale para os planos do MPR.

#if canImport(AppKit)
import AppKit
#endif
import Foundation
import IsiXPluginKit

@MainActor final class LevelMarker {
    /// De que exame, e de que parte da coluna, é uma janela.
    struct Place: Hashable {
        var study: String
        /// O referencial das coordenadas: se o paciente foi reposicionado, os discos de uma série não valem para a outra.
        var reference: String?
        /// O disco em que a contagem começa nesta parte da coluna.
        var start: DiscLevel

        func isAligned(with other: Place) -> Bool { study == other.study && reference == other.reference }
    }

    /// Os discos marcados em uma parte da coluna.
    struct Spine {
        var place: Place
        var levels: SpineLevels
    }

    private struct Marking {
        var study: String
        /// Como estava, para desistir.
        var before: [Spine]
        /// A janela do último clique e, em `spines`, a coluna em que ele entrou.
        var place: Place
        var current: Int?
        /// O disco que o mouse está levando.
        var dragged: Int?
        var refused = false
    }

    private struct Reconstruction {
        var window: IsiXMPRWindow
        var place: Place
        var overlays: [IsiXObservation]
    }

    private let context: IsiXPluginContext
    private let draw: @MainActor @Sendable ([ImageLabel], CGContext, Double?) -> Void
    /// O disco em que a contagem começa em uma janela.
    var firstDisc: @MainActor (IsiXViewer) -> DiscLevel = { _ in .l5s1 }
    /// O referencial das coordenadas de uma série.
    var reference: @MainActor (_ series: String) -> String?
    /// Terminou de marcar.
    var finished: @MainActor (MeasureOutcome) -> Void = { _ in }
    /// Começou ou parou de precisar das teclas do MPR.
    var captureKeys: @MainActor (_ isOn: Bool) -> Void = { _ in }

    private(set) var spines: [Spine] = []
    private var marking: Marking?
    private var input: [IsiXObservation] = []
    private var overlays: [IsiXViewerID: IsiXObservation] = [:]
    private var reconstructions: [UUID: Reconstruction] = [:]
    /// As séries já vistas: a cada desenho não se volta ao banco de dados.
    private var places: [String: Place] = [:]

    init(context: IsiXPluginContext, draw: @escaping @MainActor @Sendable ([ImageLabel], CGContext, Double?) -> Void) {
        self.context = context
        self.draw = draw
        reference = { uid in (try? context.database()).flatMap { HeaderReader.header(ofSeries: uid, database: $0) }?.frameOfReference }
    }

    func isMarking(_ study: String?) -> Bool { marking != nil && marking?.study == study }

    // MARK: o modo de marcar

    /// Começa a marcar os discos do exame desta janela, ou a corrigir os já marcados.
    func start(_ front: IsiXViewer) throws {
        guard let place = longitudinalPlaces(front).first else {
            throw PluginFailure("Abra o sagital da coluna e repita: os níveis são marcados com um clique em cada disco.")
        }
        stop()
        marking = Marking(study: place.study, before: spines.filter { $0.place.study == place.study }, place: place)
        input = [try context.interceptInput([.mouseDown, .mouseDragged, .mouseUp]) { [weak self] in self?.handle($0) ?? false },
                 try context.interceptMPRInput { [weak self] in self?.handle($0) ?? false }]
        captureKeys(true)
        refresh(place.study)
    }

    /// Termina, com um resumo do que foi marcado.
    func finish(isQuiet: Bool = false) {
        guard let study = marking?.study else { return }
        stop()
        let marked = spines.filter { $0.place.study == study }.sorted { ($0.levels.discs.first?.level.index ?? 0) < ($1.levels.discs.first?.level.index ?? 0) }
        guard !marked.isEmpty else { return }
        let names = marked.map { Self.range($0.levels) }.joined(separator: "; "), slices = transverseWindows(of: study)
        // Dois níveis aqui são duas séries axiais na tela em discos diferentes.
        let levels = slices.compactMap(\.level).reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
        PluginLog.note("\(Palette.levels): \(names); no axial, \(levels.isEmpty ? "nenhum nível" : levels.joined(separator: " e "))")
        guard !isQuiet else { return }
        var text = names + ". O nível aparece no alto de cada corte axial deste exame."
        if let missing = marked.compactMap(\.levels.missing).first {
            text += "\nConfira: parece faltar um disco entre \(missing.above.name) e \(missing.below.name). Os níveis com “?” dependem dele."
        }
        if marked.contains(where: \.levels.isDisputed) {
            text += "\nConfira: a distância entre as duas partes e os nomes delas não combinam. R de novo, e ↑ ou ↓ trocam os da janela da frente."
        }
        if slices.contains(where: { slice in !marked.contains { $0.place.isAligned(with: slice.place) } }) {
            text += "\nUm axial aberto foi feito com outro posicionamento do paciente: nele o nível não aparece."
        }
        finished(MeasureOutcome(title: "Níveis da coluna", text: text, copyText: ""))
    }

    /// Desiste: volta ao que estava marcado antes.
    private func cancel() {
        guard let marking else { return }
        spines = spines.filter { $0.place.study != marking.study } + marking.before
        stop()
    }

    private func stop() {
        input.forEach { $0.invalidate() }
        input = []
        guard let study = marking?.study else { return }
        captureKeys(false)
        marking = nil
        spines.removeAll { $0.levels.isEmpty }
        refresh(study)
    }

    private static func range(_ levels: SpineLevels) -> String {
        let names = levels.discs.map(\.level.name)
        return names.count == 1 ? names[0] : "\(names.first ?? "") a \(names.last ?? "")"
    }

    /// As teclas do modo de marcar, com o sagital na frente; verdadeiro se era uma delas. Com outra janela na frente, em geral a axial,
    /// quem aperta uma tecla já terminou, e ela é do IsiX.
    func handleKey(_ press: KeyPress, in viewer: IsiXViewer? = nil) -> Bool {
        guard let study = marking?.study, !press.command, !press.control, !press.option else { return false }
        switch (press.keyCode, press.characters?.lowercased()) {
        case (36, _), (76, _):
            finish()
            return true
        case (53, _):
            cancel()
            return true
        case _ where viewer.map({ !canMark(in: $0, study) }) ?? false:
            finish()
            return false
        // ⌫ desfaz o último clique, onde quer que ele esteja; as outras valem para os nomes da janela da frente.
        case (51, _): change(in: marking?.current == nil ? viewer : nil) { $0.undo() }
        case (126, _): change(in: viewer) { $0.shift(-1) }
        case (125, _): change(in: viewer) { $0.shift(1) }
        case (_, "c"): change(in: viewer) { $0.start(at: .c2c3) }
        case (_, "t"), (_, "d"): change(in: viewer) { $0.start(at: .t12l1) }
        case (_, "l"): change(in: viewer) { $0.start(at: .l5s1) }
        default: return false
        }
        refresh(study)
        return true
    }

    private func canMark(in viewer: IsiXViewer, _ study: String) -> Bool {
        guard let place = place(of: viewer), let geometry = try? viewer.geometry() else { return false }
        return place.study == study && isAlongTheSpine(geometry, in: place)
    }

    /// Muda uma contagem com uma tecla.
    private func change(in viewer: IsiXViewer?, _ action: (inout SpineLevels) -> Void) {
        guard let marking else { return }
        let index = spine(of: marking, in: viewer)
        action(&spines[index].levels)
        self.marking?.place = spines[index].place
        self.marking?.current = index
        self.marking?.refused = false
    }

    /// A contagem que uma tecla muda: a do último clique ou, se ela não aparece na janela da frente, a que aparece. Uma janela sem nenhum disco
    /// marcado começa outra: os nomes da outra parte da coluna não mudam.
    private func spine(of marking: Marking, in viewer: IsiXViewer?) -> Int {
        guard let viewer, let place = place(of: viewer), let geometry = try? viewer.geometry() else {
            return marking.current ?? spines.firstIndex { $0.place == marking.place } ?? newSpine(at: marking.place)
        }
        let shown = spines.indices.filter { spines[$0].place.isAligned(with: place) && isShown(spines[$0].levels, in: geometry) }
        if let current = marking.current, shown.contains(current) || shown.isEmpty && spines[current].levels.isEmpty { return current }
        return shown.first ?? newSpine(at: place)
    }

    /// Uma contagem ainda sem discos neste lugar.
    private func newSpine(at place: Place) -> Int {
        if let index = spines.firstIndex(where: { $0.place == place && $0.levels.isEmpty }) { return index }
        spines.append(Spine(place: place, levels: SpineLevels(first: place.start)))
        return spines.count - 1
    }

    /// A contagem em que um clique entra: a de um disco vizinho, para continuá-la; a que uma tecla acabou de começar; a que já aparece nesta
    /// janela; ou uma nova.
    private func spine(for point: Vec3, in place: Place, _ geometry: IsiXImageGeometry) -> Int {
        let near = spines.indices.filter { spines[$0].place.isAligned(with: place) }
            .compactMap { index in spines[index].levels.distance(to: point).map { (index: index, levels: $0) } }.sorted { $0.levels < $1.levels }
        if let first = near.first, first.levels <= SpineLevels.reach { return first.index }
        if let current = marking?.current, spines[current].levels.isEmpty, spines[current].place.isAligned(with: place) { return current }
        return near.first { spines[$0.index].place == place && isShown(spines[$0.index].levels, in: geometry) }?.index ?? newSpine(at: place)
    }

    /// Se algum disco marcado está no campo desta imagem.
    private func isShown(_ levels: SpineLevels, in geometry: IsiXImageGeometry) -> Bool {
        levels.clicks.contains { click in
            let pixel = geometry.pixelPoint(of: IsiXVector3(x: click.x, y: click.y, z: click.z))
            return pixel.x >= 0 && pixel.y >= 0 && pixel.x <= Double(geometry.columns) && pixel.y <= Double(geometry.rows)
        }
    }

    /// Confere entre si as contagens de um exame.
    private func compareSpines(of study: String) {
        let mine = spines.indices.filter { spines[$0].place.study == study }
        let disputed = mine.filter { index in
            mine.contains { $0 != index && spines[$0].place.isAligned(with: spines[index].place) && spines[$0].levels.disagrees(with: spines[index].levels) }
        }
        for index in mine { spines[index].levels.isDisputed = disputed.contains(index) }
    }

    // MARK: o mouse

    private func handle(_ input: IsiXViewerInput) -> Bool {
        guard let viewer = try? context.viewer(withID: input.viewerID), let place = place(of: viewer),
              let geometry = try? viewer.geometry(slice: input.position.slice, phase: input.position.phase) else { return false }
        return handle(input.kind, at: Vec3(geometry.patientPoint(of: input.location)), in: place, geometry, input.modifierFlags)
    }

    private func handle(_ input: IsiXMPRInput) -> Bool {
        guard let place = reconstructions[input.windowID]?.place else { return false }
        return handle(input.kind, at: Vec3(input.patientPoint), in: place, input.plane.geometry, input.modifierFlags)
    }

    /// Verdadeiro se o clique é da marcação; os outros seguem para o IsiX.
    private func handle(_ kind: IsiXViewerInput.Kind, at point: Vec3, in place: Place, _ geometry: IsiXImageGeometry,
                        _ keys: NSEvent.ModifierFlags) -> Bool {
        guard let marking else { return false }
        switch kind {
        case .mouseDown:
            guard keys.isDisjoint(with: [.control, .option, .command, .shift]) else { return false }
            guard place.study == marking.study, isAlongTheSpine(geometry, in: place) else {
                // Quem clica em outra janela, em geral a axial, terminou.
                finish()
                return false
            }
            let index = spine(for: point, in: place, geometry), isMarked = spines[index].levels.mark(point)
            self.marking?.place = place
            self.marking?.current = index
            self.marking?.dragged = spines[index].levels.index(near: point)
            self.marking?.refused = !isMarked
            refresh(marking.study)
            return true
        case .mouseDragged:
            guard let index = marking.current, let dragged = marking.dragged else { return false }
            spines[index].levels.move(dragged, to: point)
            redraw(marking.study)
            return true
        case .mouseUp:
            self.marking?.dragged = nil
            return marking.dragged != nil
        default:
            return false
        }
    }

    // MARK: o que se escreve em cada janela

    /// O que escrever em um corte: no axial, o nível dele; no sagital e no coronal, o nome de cada disco.
    private func labels(in place: Place, _ geometry: IsiXImageGeometry) -> [ImageLabel] {
        if let level = level(of: geometry, in: place) { return [ImageLabel(text: level, style: .level, place: .top)] }
        let isMarking = marking?.study == place.study, plane = Plane(geometry)
        var labels = spines.filter { $0.place.isAligned(with: place) }.flatMap { $0.levels.sideLabels(origin: plane.origin, normal: plane.normal) }.map {
            ImageLabel(text: $0.text, style: .disc, place: .beside(plane.pixel($0.disc), at: plane.pixel($0.place)), showsDot: isMarking)
        }
        if isMarking, isAlongTheSpine(geometry, in: place) { labels.append(ImageLabel(text: hint(in: place, geometry), style: .hint, place: .top)) }
        return labels
    }

    private func level(of geometry: IsiXImageGeometry, in place: Place) -> String? {
        let plane = Plane(geometry)
        return spines.lazy.filter { $0.place.isAligned(with: place) }
            .compactMap { $0.levels.label(origin: plane.origin, normal: plane.normal, center: plane.center) }.first
    }

    private func hint(in place: Place, _ geometry: IsiXImageGeometry) -> String {
        let current = (marking?.place == place ? marking?.current : nil).map { spines[$0].levels }
        let levels = current.flatMap { $0.isEmpty || isShown($0, in: geometry) ? $0 : nil }
            ?? spines.first { $0.place.isAligned(with: place) && isShown($0.levels, in: geometry) }?.levels ?? SpineLevels(first: place.start)
        if levels.isEmpty { return "Clique no disco \(levels.first.name)\n↑ ↓ trocam o nível" }
        if marking?.refused == true { return "Abaixo de S1-S2 não há disco\n↑ corrige os nomes" }
        if let missing = levels.missing { return "Parece faltar um disco\nentre \(missing.above.name) e \(missing.below.name)" }
        if levels.isDisputed { return "As duas contagens não combinam\n↑ ↓ trocam o nível" }
        return "Clique nos outros discos\n⌫ desfaz, Enter termina"
    }

    /// Uma janela abriu ou trocou de série.
    func viewerOpened(_ viewer: IsiXViewer) {
        if let study = ReportCommands.study(of: viewer), needsLabels(study) { cover(viewer) }
    }

    func viewerClosed(_ id: IsiXViewerID) { overlays.removeValue(forKey: id)?.invalidate() }

    /// Uma janela de MPR abriu, mudou de plano ou vai fechar.
    func reconstructionChanged(_ event: IsiXMPREvent) {
        if case .willClose(let id) = event {
            reconstructions.removeValue(forKey: id)?.overlays.forEach { $0.invalidate() }
        } else if !spines.isEmpty || marking != nil {
            coverReconstructions()
        }
    }

    /// O exame saiu da tela. O que foi marcado continua guardado, para quando ele voltar.
    func left(_ study: String) {
        if marking?.study == study { stop() }
    }

    func stopAll() {
        stop()
        overlays.values.forEach { $0.invalidate() }
        overlays = [:]
        reconstructions.values.flatMap(\.overlays).forEach { $0.invalidate() }
        reconstructions = [:]
    }

    private func needsLabels(_ study: String) -> Bool { marking?.study == study || spines.contains { $0.place.study == study } }

    /// Escreve em todas as janelas do exame, ou deixa de escrever.
    private func refresh(_ study: String) {
        // Uma série que ainda estava chegando pode agora dizer o referencial dela.
        places = places.filter { $0.value.study != study || $0.value.reference != nil }
        let isNeeded = needsLabels(study)
        for viewer in viewers(of: study) { if isNeeded { cover(viewer) } else { viewerClosed(viewer.id) } }
        if isNeeded { coverReconstructions() }
        redraw(study)
    }

    private func coverReconstructions() {
        for window in (try? context.mprWindows()) ?? [] where reconstructions[window.id] == nil {
            if let place = place(of: window), needsLabels(place.study) { cover(window, in: place) }
        }
    }

    private func redraw(_ study: String) {
        compareSpines(of: study)
        for viewer in viewers(of: study) { viewer.setNeedsDisplay() }
        for item in reconstructions.values where item.place.study == study {
            for plane in Self.planes { item.window.setNeedsDisplay(on: plane) }
        }
    }

    /// Os planos de uma janela de MPR.
    private static let planes = 0..<3

    private func cover(_ viewer: IsiXViewer) {
        guard overlays[viewer.id] == nil else { return }
        overlays[viewer.id] = try? viewer.addOverlay { [weak self] overlay in
            guard let self, let viewer = try? self.context.viewer(withID: overlay.viewerID), let place = self.place(of: viewer),
                  let geometry = try? viewer.geometry(slice: overlay.position.slice, phase: overlay.position.phase) else { return }
            self.write(self.labels(in: place, geometry), on: overlay.cgContext, pointSize: Double(overlay.pointSize))
        }
    }

    private func cover(_ window: IsiXMPRWindow, in place: Place) {
        reconstructions[window.id] = Reconstruction(window: window, place: place, overlays: Self.planes.compactMap { index in
            try? window.addOverlay(on: index) { [weak self, weak window] plane, canvas in
                guard let self else { return }
                var labels = self.labels(in: place, plane.geometry)
                if labels.contains(where: { $0.place == .top }), let cross = (try? window?.snapshot())?.cross {
                    for index in labels.indices where labels[index].place == .top { labels[index].axes = plane.geometry.pixelPoint(of: cross) }
                }
                self.write(labels, on: canvas, pointSize: nil)
            }
        })
    }

    private func write(_ labels: [ImageLabel], on canvas: CGContext, pointSize: Double?) {
        if !labels.isEmpty { draw(labels, canvas, pointSize) }
    }

    // MARK: as janelas do exame

    private func viewers(of study: String) -> [IsiXViewer] { ((try? context.openViewers()) ?? []).filter { ReportCommands.study(of: $0) == study } }

    private func place(of viewer: IsiXViewer) -> Place? {
        guard let study = ReportCommands.study(of: viewer), let series = try? viewer.series() else { return nil }
        let uid = series.seriesInstanceUID ?? ""
        if let known = places[uid], known.study == study { return known }
        let place = Place(study: study, reference: reference(uid), start: firstDisc(viewer))
        if !uid.isEmpty { places[uid] = place }
        return place
    }

    /// O MPR é do exame da série de onde ele veio. A reconstrução curva não tem um plano só.
    private func place(of window: IsiXMPRWindow) -> Place? {
        guard let scene = try? window.snapshot(), scene.kind != .curved, let source = try? context.viewer(withID: scene.source) else { return nil }
        return place(of: source)
    }

    /// Onde os discos deste exame podem ser clicados: primeiro na janela da frente.
    private func longitudinalPlaces(_ front: IsiXViewer) -> [Place] {
        guard let study = ReportCommands.study(of: front) else { return [] }
        let windows = [front] + viewers(of: study).filter { $0.id != front.id }
        let series = windows.filter { (try? $0.geometry()).map { Plane($0).isLongitudinal } ?? false }.compactMap(place(of:))
        guard series.isEmpty else { return series }
        return ((try? context.mprWindows()) ?? []).filter { window in
            (try? window.snapshot())?.planes.contains { Plane($0.geometry).isLongitudinal } ?? false
        }.compactMap(place(of:)).filter { $0.study == study }
    }

    /// Os axiais abertos do exame, com o nível em que cada um está.
    private func transverseWindows(of study: String) -> [(place: Place, level: String?)] {
        viewers(of: study).compactMap { viewer in
            guard let place = place(of: viewer), let geometry = try? viewer.geometry(), !Plane(geometry).isLongitudinal else { return nil }
            return (place, level(of: geometry, in: place))
        }
    }

    /// Um corte em que os discos podem ser clicados. O axial muito inclinado, no disco L5-S1, não é um deles.
    private func isAlongTheSpine(_ geometry: IsiXImageGeometry, in place: Place) -> Bool {
        Plane(geometry).isLongitudinal && level(of: geometry, in: place) == nil
    }

    /// O plano de uma imagem.
    private struct Plane {
        var geometry: IsiXImageGeometry
        var origin: Vec3
        var normal: Vec3

        init(_ geometry: IsiXImageGeometry) {
            self.geometry = geometry
            origin = Vec3(geometry.imagePosition)
            normal = Vec3(geometry.rowDirection).cross(Vec3(geometry.columnDirection))
        }

        var center: Vec3 { Vec3(geometry.patientPoint(of: IsiXPixelPoint(x: Double(geometry.columns) / 2, y: Double(geometry.rows) / 2))) }

        /// Sagital ou coronal, e não axial.
        var isLongitudinal: Bool { SpineLevels.isAlong(normal) }

        func pixel(_ point: Vec3) -> IsiXPixelPoint { geometry.pixelPoint(of: IsiXVector3(x: point.x, y: point.y, z: point.z)) }
    }
}
