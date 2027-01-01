import XCTest
import IsiXPluginKit
@testable import NeuroLaudo

/// A série que entra em uma janela abre onde se estava naquele plano do paciente.
final class PlaceKeeperTests: XCTestCase {
    private typealias Slices = [(geometry: IsiXImageGeometry, pixels: IsiXPixelData)]

    /// Um exame do IsiX, com a ordem dos avisos que se viu no Mac.
    @MainActor private final class Screen {
        let h: Harness

        init(frame: @escaping @MainActor (String) -> String? = { _ in "1.2.3" }) throws {
            h = try Harness()
            h.settings.set(false, forKey: AutoOpen.settingsKey)
            h.loadStudies()
            try XCTUnwrap(h.plugin.keeper).frame = frame
        }

        private func tell(_ window: IsiXViewer, _ slice: Int) throws {
            try window.setCurrentSlice(slice)
            h.context.stubEmit(.sliceChanged(window.id, IsiXSlicePosition(slice: slice, phase: 0)), kind: .sliceChanged)
        }

        /// O usuário leva uma janela até um corte, e as outras (`others`), sincronizadas, vão junto.
        func scroll(_ window: IsiXViewer, to slice: Int, with others: [IsiXViewer] = []) throws {
            for item in [window] + others { try tell(item, slice) }
        }

        func open(_ series: String, _ slices: Slices, choice: Int = 0, dragging others: [IsiXViewer] = []) throws -> IsiXViewer {
            let window = try appear(series, slices, choice: choice, dragging: others)
            _ = try end(window)
            return window
        }

        /// Uma janela nova. O IsiX escolhe um corte (`choice`), leva a ele as que rolam junto e só depois avisa que ela abriu (`end`).
        func appear(_ series: String, _ slices: Slices, choice: Int, dragging others: [IsiXViewer] = []) throws -> IsiXViewer {
            let summary = IsiXSeriesSummary(stubSliceCount: slices.count, studyInstanceUID: "study-1", seriesInstanceUID: series, seriesDescription: series, modality: "MR")
            let window = IsiXViewer(stubSeries: summary, geometry: slices[0].geometry)
            window.stubSlices = slices
            h.context.stubViewers.append(window)
            try finish(window, choice, others)
            return window
        }

        /// Outra série na mesma janela, até o corte que o IsiX escolhe. Falta o aviso de que ela abriu (`end`).
        func begin(_ window: IsiXViewer, _ series: String, _ slices: Slices, choice: Int, dragging others: [IsiXViewer] = []) throws {
            let slice = try window.currentPosition().slice
            for step in [slice, slice, 0] { try tell(window, step) }
            // Enquanto troca, ele avisa do primeiro corte de uma janela que, para o kit, não existe.
            h.context.stubViewers.removeAll { $0 === window }
            try tell(window, 0)
            h.context.stubViewers.append(window)
            window.stubSeries.seriesInstanceUID = series
            window.stubSeries.sliceCount = slices.count
            window.stubSlices = slices
            try finish(window, choice, others)
        }

        func end(_ window: IsiXViewer) throws -> Int {
            h.context.stubEmit(.viewerOpened(window.id), kind: .viewerOpened)
            return try window.currentPosition().slice
        }

        /// O corte em que a janela fica depois da troca.
        func swap(_ window: IsiXViewer, to series: String, _ slices: Slices, choice: Int, dragging others: [IsiXViewer] = []) throws -> Int {
            try begin(window, series, slices, choice: choice, dragging: others)
            return try end(window)
        }

        private func finish(_ window: IsiXViewer, _ choice: Int, _ others: [IsiXViewer]) throws {
            for item in [window, window] + others { try tell(item, choice) }
        }
    }

    private static func slices(_ planes: [(center: Vec3, row: Vec3, column: Vec3)]) throws -> Slices {
        let pixels = IsiXPixelData.float32(try IsiXPixelBuffer(width: 64, height: 64, samples: [Float](repeating: 0, count: 64 * 64)))
        func vector(_ v: Vec3) -> IsiXVector3 { IsiXVector3(x: v.x, y: v.y, z: v.z) }
        return planes.map { plane in
            let corner = plane.center + (plane.row + plane.column) * -102.4
            return (IsiXImageGeometry(columns: 64, rows: 64, columnSpacing: 3.2, rowSpacing: 3.2, imagePosition: vector(corner), rowDirection: vector(plane.row),
                                      columnDirection: vector(plane.column), sliceThickness: 4, sliceInterval: 5, sliceLocation: corner.z), pixels)
        }
    }

    /// Cinco blocos de quatro cortes, um por disco, de L5-S1 a L1-L2, cada um com a sua inclinação (em graus).
    private static func axial(_ tilts: [Double] = [32, 23, 14, 5, -4], isFromTheTop: Bool = false, height: Double = 0) throws -> Slices {
        let discs: [(y: Double, z: Double)] = [(14, -72), (4, -36), (0, 0), (-2, 36), (0, 72)]
        let all = try slices(zip(discs, tilts).flatMap { disc, tilt in
            let angle = tilt * .pi / 180, behind = Vec3(x: 0, y: cos(angle), z: sin(angle)), up = Vec3(x: 0, y: -sin(angle), z: cos(angle))
            return [-7.5, -2.5, 2.5, 7.5].map { (Vec3(x: 0, y: disc.y, z: disc.z + height) + up * $0 + behind * 25, Vec3(x: 1, y: 0, z: 0), behind) }
        })
        return isFromTheTop ? all.reversed() : all
    }

    /// A imagem de referência que a GE põe antes dos cortes reformatados, em outro plano.
    private static func reference() throws -> Slices { try slices([(Vec3(x: 0, y: 0, z: 0), Vec3(x: 0, y: 1, z: 0), Vec3(x: 0, y: 0, z: -1))]) }

    private static func sagittal(_ count: Int = 19) throws -> Slices {
        try slices((0..<count).map { (Vec3(x: Double($0) * 5 - 45, y: 0, z: 0), Vec3(x: 0, y: 1, z: 0), Vec3(x: 0, y: 0, z: -1)) })
    }

    private func onMain(_ body: @MainActor () throws -> Void) throws { try MainActor.assumeIsolated { try body() } }

    // MARK: a mesma janela, no mesmo plano

    func testNextSeriesOfTheWindowOpensOnTheSameDisc() throws {
        try onMain {
            @MainActor func end(from slices: [Int], to new: Slices, choice: Int) throws -> Int {
                let screen = try Screen(), window = try screen.open("t2", try Self.axial())
                for slice in slices { try screen.scroll(window, to: slice) }
                return try screen.swap(window, to: "t1", new, choice: choice)
            }
            let axial = try Self.axial()
            XCTAssertEqual(try end(from: [12, 13], to: axial, choice: 11), 13, "o IsiX escolheu o disco de baixo")
            XCTAssertEqual(try end(from: [12, 13], to: axial, choice: 13), 13)
            XCTAssertEqual(try end(from: [6, 1], to: axial, choice: 3), 1)
            XCTAssertEqual(try end(from: [6, 0], to: axial, choice: 3), 0, "o usuário é que foi ao primeiro corte")
            // Com outra inclinação e numerada ao contrário, a que passa pelo mesmo ponto.
            XCTAssertEqual(try end(from: [13], to: try Self.axial([28, 20, 14, 8, 0], isFromTheTop: true), choice: 2), 6)
        }
    }

    func testAReferenceImageBeforeTheSlicesChangesNothing() throws {
        try onMain {
            let axial = try Self.axial(), withReference = try Self.reference() + axial
            let screen = try Screen(), window = try screen.open("t2", axial)
            try screen.scroll(window, to: 13)
            XCTAssertEqual(try screen.swap(window, to: "recon", withReference, choice: 11), 14)
            try screen.scroll(window, to: 7)
            XCTAssertEqual(try screen.swap(window, to: "t1", axial, choice: 11), 6, "e a série com ela também diz onde se estava")
        }
    }

    /// ⌘→ troca as duas janelas de uma vez. A primeira, já no corte errado, arrasta a segunda antes da troca dela.
    func testTwoWindowsSwappedAtOnceStayOnTheSameDisc() throws {
        try onMain {
            let screen = try Screen(), axial = try Self.axial()
            let left = try screen.open("t2", axial), right = try screen.open("t1", axial, dragging: [left])
            try screen.scroll(left, to: 13, with: [right])
            try screen.begin(left, "t1c", axial, choice: 11, dragging: [right])
            try screen.begin(right, "swi", axial, choice: 11)
            XCTAssertEqual(try screen.end(left), 13)
            XCTAssertEqual(try screen.end(right), 13)
            // Uma troca que não se completou não congela as outras janelas.
            try screen.begin(left, "t2", axial, choice: 11)
            screen.h.advance(60)
            try screen.scroll(right, to: 5)
            XCTAssertEqual(try screen.swap(right, to: "t1", axial, choice: 3), 5)
        }
    }

    func testNextSeriesStaysWhereIsiXPutItWithoutACommonPlace() throws {
        try onMain {
            let axial = try Self.axial(), apart = try Screen(frame: { $0 }), window = try apart.open("t2", axial)
            try apart.scroll(window, to: 13)
            XCTAssertEqual(try apart.swap(window, to: "t1", axial, choice: 11), 11, "o paciente saiu da mesa entre as duas")
            // Uma sagital não tem o corte do axial, e uma série só dos dois discos de baixo não tem o de cima.
            let screen = try Screen(), other = try screen.open("t2", axial)
            try screen.scroll(other, to: 18)
            XCTAssertEqual(try screen.swap(other, to: "sag", try Self.sagittal(), choice: 11), 11)
            XCTAssertEqual(try screen.swap(other, to: "baixo", Array(axial.prefix(8)), choice: 7), 7)
        }
    }

    // MARK: outro plano, ou outra janela

    /// Um axial aberto na janela de um sagital vai para o disco dos outros axiais, em vez de levar todos ao primeiro corte.
    func testSeriesOfAnotherPlaneOpensOnTheDiscOfTheOtherWindows() throws {
        try onMain {
            let screen = try Screen(), axial = try Self.axial()
            let sagittal = try screen.open("sag", try Self.sagittal()), below = try screen.open("t2", axial)
            try screen.scroll(sagittal, to: 9)
            try screen.scroll(below, to: 13)
            XCTAssertEqual(try screen.swap(sagittal, to: "t1", axial, choice: 0, dragging: [below]), 13)
            // Também em uma janela nova.
            try screen.scroll(below, to: 6, with: [sagittal])
            let new = try screen.open("t1c", axial, choice: 0, dragging: [below, sagittal])
            XCTAssertEqual(try new.currentPosition().slice, 6)
        }
    }

    /// Com uma janela só: do sagital ao axial e de volta, cada plano fica onde estava.
    func testGoingBackToAPlaneReturnsToItsPlace() throws {
        try onMain {
            let screen = try Screen(), axial = try Self.axial(), sagittal = try Self.sagittal()
            let window = try screen.open("sag-t2", sagittal)
            try screen.scroll(window, to: 7)
            XCTAssertEqual(try screen.swap(window, to: "t2", axial, choice: 0), 0)
            try screen.scroll(window, to: 14)
            XCTAssertEqual(try screen.swap(window, to: "sag-t1", sagittal, choice: 0), 7)
            XCTAssertEqual(try screen.swap(window, to: "t1", axial, choice: 0), 14)
            // A janela dos axiais foi fechada: o disco em que ela estava ainda vale.
            let other = try screen.open("sag-stir", sagittal, choice: 7)
            screen.h.context.stubClose(window)
            XCTAssertEqual(try screen.swap(other, to: "t2", axial, choice: 0), 14)
        }
    }

    /// Cervical e lombar no mesmo exame: cada uma volta ao corte em que estava, embora a outra tenha sido vista depois.
    func testEachRegionReturnsToItsOwnPlace() throws {
        try onMain {
            let screen = try Screen(), lumbar = try Self.axial(), cervical = try Self.axial(height: 400)
            let window = try screen.open("cervical", cervical)
            try screen.scroll(window, to: 3)
            XCTAssertEqual(try screen.swap(window, to: "lombar", lumbar, choice: 0), 0)
            try screen.scroll(window, to: 14)
            XCTAssertEqual(try screen.swap(window, to: "cervical", cervical, choice: 19), 3)
            XCTAssertEqual(try screen.swap(window, to: "lombar-t1", lumbar, choice: 19), 14)
        }
    }

    /// Os quadros de um MIP que gira em torno da cabeça são vistas, e não lugares.
    func testTurningProjectionStartsOnItsFirstView() throws {
        try onMain {
            let turning = try Self.slices((0..<36).map { frame in
                let angle = Double(frame) * .pi / 18
                return (Vec3(x: 0, y: 10, z: 0), Vec3(x: cos(angle), y: sin(angle), z: 0), Vec3(x: 0, y: 0, z: -1))
            })
            let screen = try Screen(), sagittal = try Self.sagittal(), window = try screen.open("sag-t2", sagittal)
            try screen.scroll(window, to: 7)
            XCTAssertEqual(try screen.swap(window, to: "mip", turning, choice: 0), 0, "a vista de frente, e não a de lado")
            try screen.scroll(window, to: 9)
            XCTAssertEqual(try screen.swap(window, to: "sag-t1", sagittal, choice: 0), 7, "o lugar é o da última série de cortes")
        }
    }

    /// Um localizador em três planos também não diz onde se lia.
    func testLocalizerIsNotAPlace() throws {
        try onMain {
            let across = Vec3(x: 1, y: 0, z: 0), back = Vec3(x: 0, y: 1, z: 0), down = Vec3(x: 0, y: 0, z: -1)
            let localizer = try Self.slices([-60.0, 0, 60].map { (Vec3(x: 0, y: 0, z: $0), across, back) } + [-20.0, 0, 20].map { (Vec3(x: $0, y: 0, z: 0), back, down) }
                + [-40.0, 0, 40].map { (Vec3(x: 0, y: $0, z: 0), across, down) })
            let screen = try Screen(), sagittal = try Self.sagittal(), window = try screen.open("sag-t2", sagittal)
            try screen.scroll(window, to: 7)
            XCTAssertEqual(try screen.swap(window, to: "loc", localizer, choice: 5), 5)
            XCTAssertEqual(try screen.swap(window, to: "sag-t1", sagittal, choice: 13), 7)
        }
    }

    /// A radiografia digital da TC, de frente e de perfil, está no plano do meio, e não onde se lia.
    func testScoutIsNotAPlace() throws {
        try onMain {
            let back = Vec3(x: 0, y: 1, z: 0), down = Vec3(x: 0, y: 0, z: -1), scout = try Self.slices([(Vec3(x: 10, y: 0, z: 0), back, down)])
            let screen = try Screen(), sagittal = try Self.sagittal(), window = try screen.open("sag-moles", sagittal)
            try screen.scroll(window, to: 7)
            XCTAssertEqual(try screen.swap(window, to: "topograma", scout, choice: 0), 0)
            XCTAssertEqual(try screen.swap(window, to: "sag-osso", sagittal, choice: 13), 7)
        }
    }

    /// Uma série de cortes mais espaçados não tem o mesmo corte, só um perto. Ao voltar dela sem rolar, o lugar é o de antes.
    func testCoarseSeriesDoesNotShiftThePlace() throws {
        try onMain {
            let coarse = try Self.slices([-60.0, -25, 6, 40].map { (Vec3(x: $0, y: 0, z: 0), Vec3(x: 0, y: 1, z: 0), Vec3(x: 0, y: 0, z: -1)) })
            let screen = try Screen(), sagittal = try Self.sagittal(), window = try screen.open("sag-t2", sagittal)
            try screen.scroll(window, to: 9)
            XCTAssertEqual(try screen.swap(window, to: "grossa", coarse, choice: 0), 2)
            XCTAssertEqual(try screen.swap(window, to: "sag-t1", sagittal, choice: 10), 9)
            // Quem rolou a série mais espaçada mudou de lugar.
            XCTAssertEqual(try screen.swap(window, to: "grossa", coarse, choice: 0), 2)
            try screen.scroll(window, to: 1)
            XCTAssertEqual(try screen.swap(window, to: "sag-t2", sagittal, choice: 10), 4)
        }
    }

    /// ⌘← devolve todas as janelas de uma vez: a segunda vai para onde a primeira foi posta, e não para onde o IsiX a abriu.
    func testWindowsThatComeBackTogetherReturnToTheirPlace() throws {
        try onMain {
            let screen = try Screen(), axial = try Self.axial(), sagittal = try Self.sagittal()
            let left = try screen.open("sag-t2", sagittal), right = try screen.open("sag-t1", sagittal, dragging: [left])
            try screen.scroll(left, to: 7, with: [right])
            try screen.begin(left, "t2", axial, choice: 0)
            try screen.begin(right, "t1", axial, choice: 0, dragging: [left])
            XCTAssertEqual([try screen.end(left), try screen.end(right)], [0, 0])
            try screen.begin(left, "sag-t2", sagittal, choice: 18)
            try screen.begin(right, "sag-t1", sagittal, choice: 18, dragging: [left])
            XCTAssertEqual(try screen.end(left), 7)
            XCTAssertEqual(try screen.end(right), 7)
        }
    }

    /// Ao arrumar o exame, o complemento leva as sagitais à linha média antes de o IsiX avisar que as janelas abriram.
    func testArrangedExamStaysWhereItStarts() throws {
        try onMain {
            let screen = try Screen(), sagittal = try Self.sagittal()
            let first = try screen.open("sag-t2", sagittal, choice: 18), second = try screen.appear("sag-t1", sagittal, choice: 18)
            try screen.scroll(first, to: 9, with: [second])
            try XCTUnwrap(screen.h.plugin.keeper).settle([first, second])
            XCTAssertEqual(try screen.end(second), 9)
        }
    }

    /// Fechado o exame, a próxima leitura dele começa do começo.
    func testPlacesAreForgottenWithTheExam() throws {
        try onMain {
            let screen = try Screen(), axial = try Self.axial(), window = try screen.open("t2", axial)
            try screen.scroll(window, to: 13)
            screen.h.context.stubClose(window)
            XCTAssertEqual(try screen.open("t2", axial).currentPosition().slice, 0)
        }
    }
}
