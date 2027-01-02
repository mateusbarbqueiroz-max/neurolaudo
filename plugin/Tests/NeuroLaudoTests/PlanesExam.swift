import IsiXPluginKit
import XCTest
@testable import NeuroLaudo

/// Um paciente com a RM de hoje e a de antes, a cabeça em outra posição, para os testes de MPR.
@MainActor enum PlanesExam {
    /// Como a cabeça estava no exame anterior, em relação à de hoje.
    nonisolated static let place = RigidMove.shift(Vec3(x: 0, y: 0, z: 0), to: Vec3(x: 6, y: -9, z: 22)).moved(turn: Vec3(x: 0.15, y: -0.03, z: 0.06), shift: Vec3(x: 0, y: 0, z: 0))

    /// O encaixe certo dos dois, para os testes que não são dele.
    nonisolated static let fit: @Sendable (CoarseVolume, CoarseVolume) -> RigidFit? = { _, _ in RigidFit(move: place, score: 0.9, agreement: 0.9) }

    /// O volume de cada exame, feito uma vez só: leva quase um segundo.
    static let slices: (today: [(geometry: IsiXImageGeometry, pixels: IsiXPixelData)], before: [(geometry: IsiXImageGeometry, pixels: IsiXPixelData)]) =
        ((try? HeadPhantom(hasLesion: true).slices(.axial(every: 2.5))) ?? [], (try? HeadPhantom(place: place, gain: 1.4).slices(.axial(-80...130, every: 2.5))) ?? [])

    /// Os mesmos exames em cortes finos com o gantry inclinado, como o aparelho os fez e como o IsiX os deixa depois de corrigir.
    static let tilted = (today: both(HeadPhantom(hasLesion: true)), before: both(HeadPhantom(place: place, gain: 1.4)))

    private static func both(_ head: HeadPhantom) -> (made: [(geometry: IsiXImageGeometry, pixels: IsiXPixelData)], corrected: [(geometry: IsiXImageGeometry, pixels: IsiXPixelData)]) {
        let box = HeadPhantom.Box.tilted(20)
        return ((try? head.slices(box)) ?? [], (try? head.slices(box.straightened)) ?? [])
    }

    /// Ao abrir o MPR de uma série inclinada, o IsiX pergunta se corrige, e a resposta é esta.
    static func answerTilt(_ h: Harness, _ corrects: Bool) {
        let opens = h.desk.onOpenPlanes
        h.desk.onOpenPlanes = { [weak h] place in
            if corrects, let source = h?.context.stubViewers.first(where: { $0.stubSeries.seriesInstanceUID == place.series }) {
                source.stubSlices = (place.study == "hoje" ? tilted.today : tilted.before).corrected
            }
            return opens?(place) ?? false
        }
    }

    static func load(_ h: Harness, name: String = "RM ENCEFALO") {
        let day = 86_400.0
        h.context.stubDatabase.stubStudies = [
            IsiXStudy(stubUID: "hoje", patientID: "P1", studyDescription: name, studyDate: Date(timeIntervalSince1970: 700 * day), modalities: ["MR"]),
            IsiXStudy(stubUID: "antes", patientID: "P1", studyDescription: name, studyDate: Date(timeIntervalSince1970: 300 * day), modalities: ["MR"]),
        ]
        func series(_ uid: String, _ study: String, _ name: String, _ number: Int, _ count: Int) -> IsiXSeries {
            IsiXSeries(stubUID: uid, studyUID: study, description: name, modality: "MR", number: number, imageCount: count)
        }
        h.context.stubDatabase.stubSeries = [
            series("h-dwi", "hoje", "ep2d_diff_TRACEW", 2, 30), series("h-t1", "hoje", "t1_mprage_tra", 4, 72),
            series("a-dwi", "antes", "Ax DWI b1000", 2, 30), series("a-t1", "antes", "t1_mprage_tra", 3, 84),
        ]
        h.context.stubDatabase.stubSeriesSlices = ["h-t1": slices.today, "a-t1": slices.before]
        h.settings.set(false, forKey: AutoOpen.settingsKey)
    }

    /// Um MPR como o IsiX o abre: axial, coronal e sagital que passam por `cross`.
    static func window(of viewer: IsiXViewer, cross: IsiXVector3) -> IsiXMPRWindow {
        func plane(_ index: Int, _ row: IsiXVector3, _ column: IsiXVector3) -> IsiXMPRPlane {
            IsiXMPRPlane(stubIndex: index, geometry: IsiXImageGeometry(columns: 200, rows: 200, columnSpacing: 1, rowSpacing: 1, imagePosition: cross, rowDirection: row,
                                                                        columnDirection: column, sliceThickness: 1, sliceInterval: 1, sliceLocation: 0), measurements: [])
        }
        let x = IsiXVector3(x: 1, y: 0, z: 0), y = IsiXVector3(x: 0, y: 1, z: 0), down = IsiXVector3(x: 0, y: 0, z: -1)
        return IsiXMPRWindow(stubSnapshot: IsiXMPRSnapshot(stubSource: viewer.id, planes: [plane(0, x, y), plane(1, x, down), plane(2, y, down)], cross: cross))
    }

    /// O exame de hoje na tela com o MPR do T1 na frente, a cruz na lesão.
    static func openToday(_ h: Harness, name: String = "RM ENCEFALO") throws -> (viewer: IsiXViewer, mpr: IsiXMPRWindow) {
        load(h, name: name)
        let viewer = try XCTUnwrap(try h.context.stubDatabase.openViewer(forSeries: "h-t1"))
        let mpr = window(of: viewer, cross: IsiXVector3(x: -35, y: 10, z: 20))
        h.context.stubOpenMPR(mpr)
        h.desk.isReconstructionInFront = true
        answerPlanes(h)
        return (viewer, mpr)
    }

    /// O IsiX abre o MPR de uma série, ou traz o que já está aberto, e faz o que se pede a ele.
    static func answerPlanes(_ h: Harness) {
        h.desk.onOpenPlanes = { [weak h] place in
            guard let h, let source = h.context.stubViewers.first(where: { $0.stubSeries.seriesInstanceUID == place.series }) else { return false }
            if h.context.stubMPRWindows.contains(where: { $0.stubSnapshot.source == source.id && !$0.stubIsLost }) { return true }
            h.context.stubOpenMPR(window(of: source, cross: IsiXVector3(x: 0, y: 0, z: 25)))
            return true
        }
        h.desk.onClosePlanes = { [weak h] place in
            guard let h, let source = h.context.stubViewers.first(where: { $0.stubSeries.seriesInstanceUID == place.series }) else { return }
            for window in h.context.stubMPRWindows where window.stubSnapshot.source == source.id { h.context.stubCloseMPR(window) }
        }
        h.desk.onChangePlanes = { [weak h] place, change in
            guard let h, let source = h.context.stubViewers.first(where: { $0.stubSeries.seriesInstanceUID == place.series }) else { return }
            switch change {
            case let .look(look):
                h.context.stubMPRWindows.first { $0.stubSnapshot.source == source.id && !$0.stubIsLost }?.stubLook(look.plane, degrees: look.degrees, zoom: look.zoom)
            case let .fill(plane):
                h.desk.screens[place] = filled(h.desk.screen(of: place), plane)
            case let .slab(slab):
                h.desk.screens[place] = h.desk.screen(of: place).map { PlanesOnScreen(window: $0.window, widths: $0.widths, slab: slab) }
            }
        }
    }

    /// O IsiX troca a série de uma janela e solta os MPR que saíram dela: ficam abertos, e só se fecham se alguém os fechar.
    static func looseOnSwap(_ h: Harness) {
        var exams: [UUID: String] = [:]
        func loose() -> [IsiXMPRWindow] { h.context.stubMPRWindows.filter(\.stubIsLost) }
        h.desk.onSwap = { [weak h] place, series in
            guard let h, let viewer = h.context.stubViewers.first(where: { $0.stubSeries.seriesInstanceUID == place.series }) else { return false }
            for window in h.context.stubMPRWindows where window.stubSnapshot.source == viewer.id {
                window.stubIsLost = true
                exams[window.id] = place.study
            }
            viewer.stubSlices = h.context.stubDatabase.stubSeriesSlices[series] ?? []
            h.replace(viewer, series: series, study: place.study)
            return true
        }
        h.desk.onCloseLostPlanes = { [weak h] study in
            guard let h else { return }
            // As séries, trazidas para a frente, cobrem os MPR.
            for window in loose() where study == nil ? !h.desk.isReconstructionInFront : exams[window.id] == study { h.context.stubCloseMPR(window) }
        }
    }

    static func filled(_ screen: PlanesOnScreen?, _ plane: Int) -> PlanesOnScreen? {
        guard let screen else { return nil }
        let isFilled = screen.widths.filter { $0 > 0 }.count == 1
        return PlanesOnScreen(window: screen.window, widths: (0..<3).map { isFilled ? 400 : ($0 == plane ? 800 : 0) }, slab: screen.slab)
    }
}
