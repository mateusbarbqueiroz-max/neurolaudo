import XCTest
import IsiXPluginKit
@testable import NeuroLaudo

/// U na coluna: o nível vem da sobreposição dos sagitais. Os axiais destes testes são todos iguais, para que só o sagital possa acertar.
final class SpineCompareTests: XCTestCase {
    /// Os nomes das séries são únicos em cada teste: o que já foi lido fica guardado.
    private let mark = UUID().uuidString + "."
    private static let shift = Vec3(x: 5, y: 6, z: -37)

    private struct Exam {
        var uid: String
        var day: Double
        var table: Vec3
        /// As séries axiais: nome e alturas dos cortes, em mm, nas coordenadas do exame.
        var axial: [(name: String, heights: [Double])]
        var sagittal: String? = "SAG T2"
        /// Os cortes sagitais: quantos, a que distância e quanto o campo ficou para o lado da coluna.
        var sides = (count: 11, step: 4.0, off: 0.0)
        var modality = "MR"
        var syntax = "1.2.840.10008.1.2.1"
    }

    private static func every(_ step: Double, _ range: ClosedRange<Double>) -> [Double] { Array(stride(from: range.upperBound, through: range.lowerBound, by: -step)) }

    @MainActor private func load(_ h: Harness, _ exams: [Exam], name: String = "RM COLUNA TORACICA") throws {
        h.settings.set(false, forKey: AutoOpen.settingsKey)
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("nl-coluna-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        func save(_ slices: [PlacedSlice], _ uid: String, _ exam: Exam) throws {
            h.context.stubDatabase.stubImages[uid] = try slices.enumerated().map { index, slice in
                var image = IsiXDatabaseImage(stubSOP: "\(uid).\(index)", series: uid, study: exam.uid, modality: exam.modality)
                let file = folder.appendingPathComponent(UUID().uuidString), position = try XCTUnwrap(slice.header.position)
                try Data(slice.file(syntax: exam.syntax)).write(to: file)
                (image.file, image.instanceNumber) = (file, index + 1)
                image.sliceLocation = slice.header.plane == .axial ? position.z : position.x
                return image
            }
        }
        for exam in exams {
            h.context.stubDatabase.stubStudies.append(IsiXStudy(stubUID: exam.uid, patientID: "P1", studyDescription: name,
                                                                studyDate: Date(timeIntervalSince1970: exam.day * 86_400), modalities: [exam.modality]))
            var number = 0
            @MainActor func series(_ uid: String, _ name: String, _ count: Int) {
                number += 1
                h.context.stubDatabase.stubSeries.append(IsiXSeries(stubUID: uid, studyUID: exam.uid, description: name, modality: exam.modality, number: number, imageCount: count))
            }
            if let sagittal = exam.sagittal {
                let middle = exam.sides.count / 2, sides = (0..<exam.sides.count).map { Double($0 - middle) * exam.sides.step + exam.table.x + exam.sides.off }
                let slices = SpinePhantom(table: exam.table).sagittal(sides: sides, center: (exam.table.y, exam.table.z))
                series(mark + exam.uid + "-sag", sagittal, slices.count)
                try save(slices, mark + exam.uid + "-sag", exam)
            }
            for block in exam.axial {
                let uid = mark + exam.uid + "-" + block.name
                series(uid, block.name, block.heights.count)
                try save(block.heights.map { height in
                    var header = DicomHeader()
                    (header.orientation, header.position) = ([1, 0, 0, 0, 1, 0], Vec3(x: -80, y: -80, z: height))
                    (header.rows, header.columns, header.rowSpacingMM, header.columnSpacingMM) = (2, 2, 160, 160)
                    return PlacedSlice(header: header, pixels: [0, 0, 0, 0])
                }, uid, exam)
            }
        }
    }

    /// Os cortes de uma janela axial: um disco claro, igual em todos.
    @MainActor private func fill(_ viewer: IsiXViewer, _ heights: [Double]) throws {
        let side = 40, spacing = 4.0
        let samples: [Float] = (0..<side * side).map { index in
            let x = Double(index % side - side / 2), y = Double(index / side - side / 2)
            return x * x + y * y < 300 ? 100 : 0
        }
        viewer.stubSeries.sliceCount = heights.count
        viewer.stubSlices = try heights.map { height in
            (IsiXImageGeometry(columns: side, rows: side, columnSpacing: spacing, rowSpacing: spacing, imagePosition: IsiXVector3(x: -80, y: -80, z: height),
                               rowDirection: IsiXVector3(x: 1, y: 0, z: 0), columnDirection: IsiXVector3(x: 0, y: 1, z: 0),
                               sliceThickness: 4, sliceInterval: 5, sliceLocation: height),
             .float32(try IsiXPixelBuffer(width: side, height: side, samples: samples)))
        }
    }

    @MainActor private func open(_ h: Harness, _ exam: Exam, _ block: Int) throws -> IsiXViewer {
        let viewer = try XCTUnwrap(try h.context.stubDatabase.openViewer(forSeries: mark + exam.uid + "-" + exam.axial[block].name))
        try fill(viewer, exam.axial[block].heights)
        return viewer
    }

    /// Aperta U e devolve a janela que entrou ao lado.
    @MainActor private func pressU(_ h: Harness, _ viewer: IsiXViewer, _ other: Exam) throws -> IsiXViewer {
        XCTAssertTrue(h.context.stubPress("u", viewer: viewer))
        let opened = try XCTUnwrap(h.context.stubViewers.last)
        if let block = other.axial.first(where: { opened.stubSeries.seriesInstanceUID == mark + other.uid + "-" + $0.name }) { try fill(opened, block.heights) }
        return opened
    }

    private func name(_ viewer: IsiXViewer) -> String { MainActor.assumeIsolated { viewer.stubSeries.seriesDescription ?? "" } }

    // MARK: o nível

    private let today = Exam(uid: "hoje", day: 700, table: Vec3(x: 0, y: 0, z: 0), axial: [("AX T2", every(5, -90...95))])

    /// Uma vértebra torácica se parece com a vizinha: quem diz o nível são os sagitais.
    func testTheLevelComesFromTheSagittals() async throws { try await levelFromTheSagittals() }

    @MainActor private func levelFromTheSagittals() async throws {
        let h = try Harness(), before = Exam(uid: "antes", day: 300, table: Self.shift, axial: [("AX T2", Self.every(5, -142...70))])
        try load(h, [today, before])
        let now = try open(h, today, 0)
        try now.setCurrentSlice(12)                             // a 35 mm
        let prior = try pressU(h, now, before)
        await h.plugin.levelTask?.value
        XCTAssertEqual(before.axial[0].heights[try prior.currentPosition().slice], 35 + Self.shift.z, accuracy: 2.6)
        XCTAssertTrue(h.presenter.shown.last?.text.contains("no mesmo nível") == true, h.presenter.shown.last?.text ?? "")
        XCTAssertTrue(h.desk.isLocked)
        XCTAssertNil(h.plugin.pairShown?.twins)
    }

    /// Arquivos comprimidos não são lidos. O centro dos dois campos ainda serve, e o aviso pede para conferir.
    func testCompressedFilesGiveAnApproximateLevel() async throws { try await compressed() }

    @MainActor private func compressed() async throws {
        let h = try Harness()
        var now = today, before = Exam(uid: "antes", day: 300, table: Self.shift, axial: [("AX T2", Self.every(5, -142...70))])
        (now.syntax, before.syntax) = ("1.2.840.10008.1.2.4.70", "1.2.840.10008.1.2.4.70")
        try load(h, [now, before])
        // O leitor de verdade recusa: os pontos comprimidos vêm em outro formato. Aqui basta que não haja pontos.
        for uid in ["hoje-sag", "antes-sag"] {
            for image in h.context.stubDatabase.stubImages[mark + uid] ?? [] {
                let file = try XCTUnwrap(image.file)
                try Data(contentsOf: file).dropLast(2000).write(to: file)
            }
        }
        let viewer = try open(h, now, 0)
        try viewer.setCurrentSlice(12)
        let prior = try pressU(h, viewer, before)
        await h.plugin.levelTask?.value
        XCTAssertEqual(before.axial[0].heights[try prior.currentPosition().slice], 35 + Self.shift.z, accuracy: 15)
        XCTAssertTrue(h.presenter.shown.last?.text.contains("nível aproximado") == true, h.presenter.shown.last?.text ?? "")
    }

    func testWithoutSagittalsTheLevelIsNeverCertain() async throws { try await withoutSagittals() }

    @MainActor private func withoutSagittals() async throws {
        let h = try Harness()
        var now = today, before = Exam(uid: "antes", day: 300, table: Self.shift, axial: [("AX T2", Self.every(5, -142...70))])
        (now.sagittal, before.sagittal) = (nil, nil)
        try load(h, [now, before])
        _ = try pressU(h, try open(h, now, 0), before)
        await h.plugin.levelTask?.value
        XCTAssertTrue(h.presenter.shown.last?.text.contains("nível aproximado") == true, h.presenter.shown.last?.text ?? "")
    }

    /// No encéfalo, o conteúdo dos axiais basta, como antes.
    func testOnlyTheSpineAsksTheSagittals() async throws { try await brain() }

    @MainActor private func brain() async throws {
        let h = try Harness(), before = Exam(uid: "antes", day: 300, table: Self.shift, axial: [("AX T2", Self.every(5, -142...70))])
        try load(h, [today, before], name: "RM ENCEFALO")
        let database = try h.context.database()
        let place = SeriesPlace(study: "hoje", series: mark + "hoje-AX T2")
        let answer = await CompareCommand.spine(place, at: 35, inPrior: "antes", database: database)
        XCTAssertEqual(answer, .notSpine)
    }

    /// Crânio e coluna cervical no mesmo exame: a cabeça não acompanha o pescoço. Só as séries da coluna perguntam aos sagitais.
    func testBrainSeriesOfACombinedExam() async throws { try await combined() }

    @MainActor private func combined() async throws {
        let h = try Harness()
        var now = today, before = Exam(uid: "antes", day: 300, table: Self.shift, axial: [("AX T2", Self.every(5, -142...70))])
        now.axial = [("AX T2", Self.every(5, -90...95)), ("AX T2 ENCEFALO", Self.every(5, 60...95)), ("AX FLAIR", Self.every(5, 60...95))]
        before.axial += [("AX T2 ENCEFALO", Self.every(5, 23...58)), ("AX FLAIR", Self.every(5, 23...58))]
        try load(h, [now, before], name: "RM ENCEFALO E COLUNA CERVICAL")
        let database = try h.context.database()
        var found: [String: Bool] = [:]
        for block in now.axial {
            let answer = await CompareCommand.spine(SeriesPlace(study: "hoje", series: mark + "hoje-" + block.name), at: 70, inPrior: "antes", database: database)
            found[block.name] = answer != .notSpine
        }
        XCTAssertEqual(found, ["AX T2": true, "AX T2 ENCEFALO": false, "AX FLAIR": false])
    }

    /// Dois sagitais lado a lado: o que conta é a posição para o lado.
    func testSagittalPairUsesTheSidewaysShift() async throws { try await sagittalPair() }

    @MainActor private func sagittalPair() async throws {
        let h = try Harness(), before = Exam(uid: "antes", day: 300, table: Vec3(x: 9, y: 6, z: -37), axial: [])
        try load(h, [today, before])
        let answer = await CompareCommand.spine(SeriesPlace(study: "hoje", series: mark + "hoje-sag"), at: 0, inPrior: "antes", database: try h.context.database())
        guard case .found(let found) = answer else { return XCTFail("\(answer)") }
        XCTAssertEqual(found.trust, .certain)
        XCTAssertEqual(found.shift.x, 9, accuracy: 2)
        XCTAssertEqual(found.shift.z, -37, accuracy: 2)
    }

    /// TC: sagitais reformatados a cada milímetro, com o campo do exame anterior 11 mm para o lado. Os cortes lidos vão longe o bastante.
    func testThinCTReformatsReachFarEnough() async throws { try await thinReformats() }

    @MainActor private func thinReformats() async throws {
        let h = try Harness()
        var now = today, before = Exam(uid: "antes", day: 300, table: Self.shift, axial: [])
        (now.modality, before.modality, now.sagittal, before.sagittal) = ("CT", "CT", "SAG OSSO", "SAG OSSO")
        (now.sides, before.sides) = ((41, 1, 0), (41, 1, 11))
        try load(h, [now, before], name: "TC COLUNA TORACICA")
        let answer = await CompareCommand.spine(SeriesPlace(study: "hoje", series: mark + "hoje-sag"), at: 0, inPrior: "antes", database: try h.context.database())
        guard case .found(let found) = answer else { return XCTFail("\(answer)") }
        XCTAssertEqual(found.trust, .certain)
        XCTAssertEqual(found.shift.x, Self.shift.x, accuracy: 2)
        XCTAssertEqual(found.shift.z, Self.shift.z, accuracy: 2)
    }

    // MARK: blocos

    private let blocks = Exam(uid: "antes", day: 300, table: shift, axial: [("AX T2 LOWER", every(4, -127 ... -27)), ("AX T2 UPPER", every(5, -32...58))])

    /// O anterior tem o axial em duas partes, e a de baixo tem mais cortes: vem a que cobre o corte à mostra.
    func testTheBlockThatCoversTheSliceIsOpened() async throws { try await blockOfTheSlice() }

    @MainActor private func blockOfTheSlice() async throws {
        for (slice, wanted) in [(5, "AX T2 UPPER"), (30, "AX T2 LOWER")] {           // a 70 mm e a -55 mm
            let h = try Harness()
            try load(h, [today, blocks])
            let now = try open(h, today, 0)
            try now.setCurrentSlice(slice)
            let prior = try pressU(h, now, blocks)
            await h.plugin.levelTask?.value
            XCTAssertEqual(name(prior), wanted)
            let heights = try XCTUnwrap(blocks.axial.first { $0.name == wanted }).heights
            XCTAssertEqual(heights[try prior.currentPosition().slice], today.axial[0].heights[slice] + Self.shift.z, accuracy: 2.6)
        }
    }

    /// Com o exame antigo na frente é a mesma coisa: vem o bloco do exame novo que cobre o corte dele.
    func testFromTheOldExamTheBlockIsTheRightOneToo() async throws { try await fromTheOldExam() }

    @MainActor private func fromTheOldExam() async throws {
        var now = blocks, before = today
        (now.uid, now.day, before.uid, before.day) = ("hoje", 700, "antes", 300)
        let h = try Harness()
        try load(h, [now, before])
        let old = try open(h, before, 0)
        try old.setCurrentSlice(5)
        XCTAssertEqual(name(try pressU(h, old, now)), "AX T2 UPPER")
    }

    /// ⌘→ passa pelas séries dos dois exames: cada bloco com o que cobre o mesmo trecho, embora os nomes sejam outros.
    func testEachBlockIsPairedWithTheSameStretch() throws {
        try MainActor.assumeIsolated {
            let h = try Harness()
            var now = today
            now.axial = [("AX T2 1", Self.every(5, -90...10)), ("AX T2 2", Self.every(5, 5...95))]
            try load(h, [now, blocks])
            let plans = try CompareCommand.plans(current: "hoje", prior: "antes", database: try h.context.database())
            XCTAssertEqual(plans.map { $0.priorSeries.description }, ["SAG T2", "AX T2 LOWER", "AX T2 UPPER"])
        }
    }

    // MARK: nível que o exame anterior não tem

    /// O anterior só tem a metade de baixo. Em cima, o aviso diz isso; ao descer, os dois se encontram no nível certo.
    func testLevelThatThePriorDoesNotCover() async throws { try await outside() }

    @MainActor private func outside() async throws {
        let h = try Harness(), before = Exam(uid: "antes", day: 300, table: Self.shift, axial: [("AX T2", Self.every(5, -127 ... -27))])
        try load(h, [today, before])
        let now = try open(h, today, 0)
        try now.setCurrentSlice(3)                              // a 80 mm: no anterior, 43 mm; ele começa em -27
        let prior = try pressU(h, now, before)
        await h.plugin.levelTask?.value
        XCTAssertEqual(try prior.currentPosition().slice, 0)
        XCTAssertTrue(h.presenter.shown.last?.text.contains("não tem corte neste nível") == true, h.presenter.shown.last?.text ?? "")
        h.desk.together = []
        for slice in [4, 16, 17, 20, 37] {
            h.context.stubEmit(.sliceChanged(now.id, IsiXSlicePosition(slice: slice, phase: 0)), kind: .sliceChanged)
        }
        let pairs = h.desk.together.map { [$0[mark + "hoje-AX T2"] ?? -1, $0[mark + "antes-AX T2"] ?? -1] }
        // O corte 17 está a 10 mm: no anterior, -27, o primeiro.
        XCTAssertEqual(pairs, [[4, 0], [16, 0], [17, 0], [20, 3], [37, 20]])
    }
}
