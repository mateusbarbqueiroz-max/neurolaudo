import XCTest
import IsiXPluginKit
@testable import NeuroLaudo

/// Coluna em blocos axiais, no IsiX de imitação: a faixa de cada série vem dos cortes, e K passa de um bloco para o outro nas mesmas janelas.
final class PartsTests: XCTestCase {
    private struct Item {
        var uid: String
        var name: String
        var plane: ImagePlane
        /// Do corte mais baixo ao mais alto ou, no sagital, a altura do campo.
        var range: ClosedRange<Double>
        var images = 20
        /// Inclinação dos cortes axiais, em graus.
        var tilt = 0.0
        /// Antes dos cortes axiais, a imagem de referência da GE: um sagital, que o IsiX põe na altura do lado do paciente em que ela está.
        var reference: Double?
    }

    /// Os nomes das séries são únicos em cada teste: o leitor de cabeçalhos guarda o que já leu.
    private let mark = UUID().uuidString + "."

    private func onMain(_ body: @MainActor (Harness) throws -> Void) throws {
        try MainActor.assumeIsolated {
            let h = try Harness()
            h.desk.onSwap = { [weak h] place, series in
                guard let h, let viewer = h.context.stubViewers.first(where: { $0.stubSeries.seriesInstanceUID == place.series }) else { return false }
                h.replace(viewer, series: series, study: place.study)
                return true
            }
            try body(h)
        }
    }

    /// Um corte no disco, com a posição e a inclinação no cabeçalho.
    private func file(_ position: Vec3, _ orientation: [Double], rows: Int, in folder: URL) throws -> URL {
        func text(_ values: [Double]) -> String { values.map { String(format: "%.4f", $0) }.joined(separator: "\\") }
        var file = DicomBytes()
        file.add(0x0008, 0x0008, "CS", "ORIGINAL\\PRIMARY")
        file.add(0x0018, 0x0050, "DS", "4")
        file.add(0x0020, 0x0032, "DS", text([position.x, position.y, position.z]))
        file.add(0x0020, 0x0037, "DS", text(orientation))
        file.add(0x0020, 0x0052, "UI", "1.2.826.0.1")
        file.add(0x0028, 0x0010, "US", raw: DicomBytes.u16(rows))
        file.add(0x0028, 0x0011, "US", raw: DicomBytes.u16(201))
        file.add(0x0028, 0x0030, "DS", "1\\1")
        let url = folder.appendingPathComponent(UUID().uuidString)
        try Data(file.bytes).write(to: url)
        return url
    }

    private func images(_ item: Item, in folder: URL) throws -> [IsiXDatabaseImage] {
        let cuts = try (0..<item.images).map { index in
            var image = IsiXDatabaseImage(stubSOP: "\(mark)\(item.uid).\(index)", series: mark + item.uid, study: "study-1", modality: "MR")
            image.instanceNumber = index + 1
            let step = Double(index) / Double(max(item.images - 1, 1)), length = item.range.upperBound - item.range.lowerBound
            if item.plane == .axial {
                // O centro do corte fica na altura pedida; o canto, por onde o IsiX diz a posição, sobe ou desce com a inclinação.
                let angle = item.tilt * .pi / 180, z = item.range.upperBound - step * length + 100 * sin(angle)
                image.file = try file(Vec3(x: -100, y: -100, z: z), [1, 0, 0, 0, cos(angle), -sin(angle)], rows: 201, in: folder)
                image.sliceLocation = z
            } else {
                image.file = try file(Vec3(x: -40 + 80 * step, y: -100, z: item.range.upperBound), [0, 1, 0, 0, 0, -1], rows: Int(length) + 1, in: folder)
                image.sliceLocation = -40 + 80 * step
            }
            return image
        }
        guard let side = item.reference else { return cuts }
        var image = IsiXDatabaseImage(stubSOP: "\(mark)\(item.uid).referencia", series: mark + item.uid, study: "study-1", modality: "MR")
        image.instanceNumber = 0
        image.file = try file(Vec3(x: side, y: -100, z: 120), [0, 1, 0, 0, 0, -1], rows: 201, in: folder)
        image.sliceLocation = side
        return [image] + cuts
    }

    @MainActor private func load(_ h: Harness, _ items: [Item]) throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("nl-partes-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        h.context.stubDatabase.stubStudies = [
            IsiXStudy(stubUID: "study-1", patientID: "P1", studyDescription: "RM COLUNA LOMBAR", studyDate: Date(timeIntervalSince1970: 8_640_000), modalities: ["MR"]),
        ]
        h.context.stubDatabase.stubSeries = items.enumerated().map { number, item in
            var one = IsiXSeries(stubUID: mark + item.uid, studyUID: "study-1", description: item.name, modality: "MR", imageCount: item.images)
            one.seriesNumber = number + 1
            return one
        }
        for item in items { h.context.stubDatabase.stubImages[mark + item.uid] = try images(item, in: folder) }
    }

    @MainActor private func shown(_ h: Harness) -> [String] {
        h.context.stubViewers.compactMap { $0.stubSeries.seriesInstanceUID?.replacingOccurrences(of: mark, with: "") }
    }

    private let lumbar = [
        Item(uid: "sag", name: "SAG T2", plane: .sagittal, range: -120...190), Item(uid: "t1", name: "SAG T1", plane: .sagittal, range: -120...190),
        Item(uid: "baixo", name: "AX T2 LOWER", plane: .axial, range: -79...19), Item(uid: "cima", name: "AX T2 UPPER", plane: .axial, range: 11...153),
        Item(uid: "t1baixo", name: "AX T1 LOWER", plane: .axial, range: -79...19), Item(uid: "t1cima", name: "AX T1 UPPER", plane: .axial, range: 11...153),
    ]

    @MainActor private func open(_ h: Harness, _ uid: String) throws -> IsiXViewer {
        try XCTUnwrap(try h.context.stubDatabase.openViewer(forSeries: mark + uid))
    }

    @MainActor private func pressK(_ h: Harness) throws -> String {
        try h.context.stubRun(NeuroLaudoPlugin.Command.protocolAuto, viewer: h.context.stubViewers.first)
        return h.presenter.shown.last?.text ?? ""
    }

    func testCoverageComesFromTheSlices() throws {
        try onMain { h in
            var items = lumbar + [Item(uid: "inclinado", name: "AX T2 DISCOS", plane: .axial, range: -60...40, tilt: 25),
                                  Item(uid: "ge-baixo", name: "AX RECON", plane: .axial, range: -60...40, reference: -125),
                                  Item(uid: "ge-cima", name: "AX RECON 2", plane: .axial, range: -60...40, reference: 125)]
            try load(h, items)
            let database = try h.context.database()
            @MainActor func coverage(_ uid: String) throws -> ClosedRange<Double>? {
                HeaderReader.measured(try HeaderReader.series(inStudy: "study-1", database: database), database: database).first { $0.uid == mark + uid }?.coverage
            }
            XCTAssertEqual(try coverage("cima"), 11...153)
            XCTAssertEqual(try coverage("ge-baixo"), -60...40, "a imagem de referência não é um corte")
            XCTAssertEqual(try coverage("ge-cima"), -60...40)
            XCTAssertEqual(try coverage("sag"), -120...190)
            let tilted = try XCTUnwrap(coverage("inclinado"))
            XCTAssertEqual(tilted.lowerBound, -60, accuracy: 0.01, "a altura é a do centro do corte, e não a do canto")
            XCTAssertEqual(tilted.upperBound, 40, accuracy: 0.01)
            // Chegaram mais imagens.
            items[3].range = -40...153
            items[3].images = 28
            try load(h, items)
            XCTAssertEqual(try coverage("cima"), -40...153)
            // Sem o arquivo dos cortes das pontas, vale a posição que o IsiX guardou; sem posição nenhuma, não se sabe.
            items += [Item(uid: "sem-pontas", name: "AX T2 A", plane: .axial, range: -30...30), Item(uid: "sem-lugar", name: "AX T2 B", plane: .axial, range: -30...30)]
            try load(h, items)
            for index in 0..<20 {
                if index != 10 { h.context.stubDatabase.stubImages[mark + "sem-pontas"]![index].file = nil }
                h.context.stubDatabase.stubImages[mark + "sem-lugar"]![index].sliceLocation = nil
            }
            XCTAssertEqual(try coverage("sem-pontas"), -30...30)
            XCTAssertNil(try coverage("sem-lugar"))
        }
    }

    func testTheExamOpensAtTheFirstPartAndSaysThereIsAnother() throws {
        try onMain { h in
            try load(h, lumbar)
            _ = try open(h, "sag")
            XCTAssertEqual(shown(h), ["sag", "t1", "cima", "t1cima"])
            XCTAssertEqual(h.presenter.shown.last?.text, "Não encontrei: STIR sagital.\nExame em 2 partes: K passa para a outra.")
        }
    }

    /// O bloco de baixo entra no lugar do de cima; o sagital, que mostra os dois, fica.
    func testKGoesToTheOtherPartInTheSameWindows() throws {
        try onMain { h in
            try load(h, lumbar)
            _ = try open(h, "sag")
            let text = try pressK(h)
            XCTAssertEqual(shown(h), ["sag", "t1", "baixo", "t1baixo"])
            XCTAssertEqual(text, "Parte 2 de 2: AX T2 LOWER; AX T1 LOWER.")
            XCTAssertEqual(h.desk.focus?.series, mark + "baixo")
            // Cada sequência continua no lugar dela.
            let order = h.desk.order.map { $0.series.replacingOccurrences(of: mark, with: "") }
            XCTAssertEqual(order, ["sag", "t1", "cima", "baixo", "t1cima", "t1baixo"])
        }
    }

    /// A janela que não tem o que mostrar no outro trecho fecha, e o que só existe nele abre.
    func testWindowsThatOnlyOnePartHas() throws {
        try onMain { h in
            try load(h, Array(lumbar.prefix(4)) + [Item(uid: "t1cima", name: "AX T1 UPPER", plane: .axial, range: 11...153),
                                                   Item(uid: "gdbaixo", name: "AX T1 POS GD LOWER", plane: .axial, range: -79...19)])
            _ = try open(h, "sag")
            XCTAssertEqual(shown(h), ["sag", "t1", "cima", "t1cima"])
            let text = try pressK(h)
            XCTAssertEqual(shown(h), ["sag", "t1", "baixo", "gdbaixo"])
            XCTAssertEqual(text, "Parte 2 de 2: AX T2 LOWER; AX T1 POS GD LOWER.")
        }
    }

    /// Depois da última parte, as outras séries; sem mais nada por ver, K volta à primeira parte.
    func testAfterTheLastPart() throws {
        try onMain { h in
            try load(h, lumbar + [Item(uid: "cor", name: "COR T2", plane: .coronal, range: -100...150)])
            _ = try open(h, "sag")
            _ = try pressK(h)
            XCTAssertEqual(try pressK(h), "Outras séries abertas: COR T2.")
            XCTAssertEqual(try pressK(h), "Parte 1 de 2: AX T2 UPPER; AX T1 UPPER.")
            XCTAssertEqual(shown(h), ["sag", "t1", "cima", "t1cima", "cor"])
            XCTAssertEqual(try pressK(h), "Parte 2 de 2: AX T2 LOWER; AX T1 LOWER.")
        }
    }

    /// Quem abre o exame por um bloco começa por ele, e K leva ao que falta.
    func testTheBlockTheUserOpenedComesFirst() throws {
        try onMain { h in
            try load(h, lumbar)
            _ = try open(h, "baixo")
            XCTAssertEqual(Set(shown(h)), ["sag", "t1", "baixo", "t1baixo"])
            XCTAssertEqual(try pressK(h), "Parte 1 de 2: AX T2 UPPER; AX T1 UPPER.")
            XCTAssertEqual(Set(shown(h)), ["sag", "t1", "cima", "t1cima"])
        }
    }

    /// Um bloco que é a primeira série do exame não foi escolha de ninguém: abre a primeira parte.
    func testTheBlockIsiXOpenedGivesItsWindow() throws {
        try onMain { h in
            try load(h, [lumbar[2], lumbar[0], lumbar[1], lumbar[3], lumbar[4], lumbar[5]])
            _ = try open(h, "baixo")
            XCTAssertEqual(shown(h), ["sag", "t1", "cima", "t1cima"])
            XCTAssertTrue(try pressK(h).hasPrefix("Parte 2 de 2"))
        }
    }

    /// As duas partes já estão na tela, lado a lado, e nada falta ver: K fica com uma delas.
    func testBothPartsOnScreen() throws {
        try onMain { h in
            try load(h, lumbar)
            _ = try open(h, "sag")
            for uid in ["baixo", "t1baixo"] { _ = try open(h, uid) }
            XCTAssertEqual(try pressK(h), "Parte 2 de 2: AX T2 LOWER; AX T1 LOWER.")
            XCTAssertEqual(shown(h), ["sag", "t1", "baixo", "t1baixo"])
            XCTAssertEqual(h.desk.focus?.series, mark + "baixo")
        }
    }

    /// Um exame de crânio não consulta cada corte de cada série.
    func testOnlyTheSpineIsMeasured() throws {
        try onMain { h in
            h.loadStudies()
            h.context.stubDatabase.stubImages["s1-flair"] = try images(Item(uid: "flair", name: "AX FLAIR", plane: .axial, range: 0...120), in: FileManager.default.temporaryDirectory)
            let before = h.context.stubDatabase.stubImageRequests
            _ = try h.context.stubDatabase.openViewer(forSeries: "s1-flair")
            XCTAssertLessThanOrEqual(h.context.stubDatabase.stubImageRequests.filter { $0 == "s1-flair" }.count - before.filter { $0 == "s1-flair" }.count, 1)
        }
    }

    /// Uma janela da parte que está na tela que nunca abriu vem antes da parte seguinte.
    func testAWindowThatDidNotOpenComesBeforeTheNextPart() throws {
        try onMain { h in
            try load(h, lumbar)
            h.context.stubDatabase.stubUnopenable = [mark + "t1cima"]
            _ = try open(h, "sag")
            XCTAssertEqual(shown(h), ["sag", "t1", "cima"])
            h.context.stubDatabase.stubUnopenable = []
            XCTAssertTrue(try pressK(h).hasPrefix("Séries abertas: AX T1 UPPER."))
            XCTAssertTrue(try pressK(h).hasPrefix("Parte 2 de 2"))
        }
    }

    /// A arrumação guardada na segunda parte vale para as duas.
    func testSavedArrangementInTheSecondPart() throws {
        try onMain { h in
            try load(h, lumbar)
            _ = try open(h, "sag")
            _ = try pressK(h)
            h.context.stubClose(try XCTUnwrap(h.context.stubViewers.first { $0.stubSeries.seriesInstanceUID == mark + "t1" }))
            h.desk.onScreen = ["baixo", "sag", "t1baixo"].map { SeriesPlace(study: "study-1", series: mark + $0) }
            try h.context.stubRun(NeuroLaudoPlugin.Command.saveArrangement, viewer: h.context.stubViewers.first)
            XCTAssertEqual(h.settings.text(forKey: SavedArrangement.key("protocolo-rm-coluna")), "T2 axial|T2 sagital|T1 axial#T1 sagital")
            let order = h.desk.order.map { $0.series.replacingOccurrences(of: mark, with: "") }
            XCTAssertEqual(Array(order.prefix(5)), ["cima", "baixo", "sag", "t1cima", "t1baixo"])
        }
    }
}
