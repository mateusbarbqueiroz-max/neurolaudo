import XCTest
import IsiXPluginKit
@testable import NeuroLaudo

/// O IsiX entrega, no lugar do nome da série, o do protocolo do aparelho. Os exames daqui têm os nomes de um GE de verdade: quase todas as
/// séries com o mesmo nome de protocolo, e uma que o IsiX parte em dois ecos.
final class SeriesTitleTests: XCTestCase {
    private struct Item {
        var uid: String
        var name: String?
        var number: Int
        var images = 20
        var proto = "BRAIN WO/W"
        var type = "ORIGINAL\\PRIMARY\\OTHER"
        var echo = 90.0
        var key: String?
        var modality = "MR"
    }

    /// Os identificadores são únicos em cada teste: o leitor de cabeçalhos guarda o que já leu.
    private let mark = UUID().uuidString + "."

    private func onMain(_ body: @MainActor (Harness) throws -> Void) throws {
        try MainActor.assumeIsolated {
            let h = try Harness()
            try body(h)
        }
    }

    private func file(_ item: Item, in folder: URL) throws -> URL {
        var file = DicomBytes()
        file.add(0x0008, 0x0008, "CS", item.type)
        if let name = item.name { file.add(0x0008, 0x103E, "LO", name) }
        file.add(0x0018, 0x0081, "DS", String(item.echo))
        file.add(0x0018, 0x1030, "LO", item.proto)
        file.add(0x0020, 0x0037, "DS", item.name?.hasPrefix("Sag") == true ? "0\\1\\0\\0\\0\\-1" : "1\\0\\0\\0\\1\\0")
        file.add(0x0028, 0x0010, "US", raw: DicomBytes.u16(256))
        file.add(0x0028, 0x0011, "US", raw: DicomBytes.u16(256))
        file.add(0x0028, 0x0030, "DS", "1\\1")
        let url = folder.appendingPathComponent(UUID().uuidString)
        try Data(file.bytes).write(to: url)
        return url
    }

    @MainActor private func load(_ h: Harness, _ items: [Item], study: String = "study-1", day: Double = 100, name: String = "RM CRANIO") throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("nl-nomes-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        let database = h.context.stubDatabase
        database.stubStudies.append(IsiXStudy(stubUID: study, patientID: "P1", studyDescription: name,
                                              studyDate: Date(timeIntervalSince1970: day * 86_400), modalities: [items.first?.modality ?? "MR"]))
        for item in items {
            database.stubSeries.append(IsiXSeries(stubUID: mark + item.uid, studyUID: study, description: item.proto, modality: item.modality,
                                                  number: item.number, imageCount: item.images, key: item.key.map { mark + $0 }))
            let url = try file(item, in: folder)
            database.stubImages[mark + (item.key ?? item.uid)] = (0..<item.images).map { index in
                var image = IsiXDatabaseImage(stubSOP: "\(mark)\(item.key ?? item.uid).\(index)", series: mark + item.uid, study: study, modality: item.modality)
                image.instanceNumber = index + 1
                image.file = url
                return image
            }
        }
    }

    /// K com o exame escolhido na lista.
    @MainActor private func pressK(_ h: Harness) throws -> String {
        h.context.stubDatabase.stubSelection = IsiXDatabaseSelection(stubStudies: [h.context.stubDatabase.stubStudies[0]])
        try h.context.stubRun(NeuroLaudoPlugin.Command.protocolAuto)
        return h.presenter.shown.last?.text ?? ""
    }

    @MainActor private func opened(_ h: Harness) -> [String] {
        h.context.stubDatabase.stubOpened.map { $0.replacingOccurrences(of: mark, with: "") }
    }

    private func brain(_ prefix: String = "") -> [Item] {
        [
            Item(uid: prefix + "dwi", name: "2D EPI DWI ASSET", number: 3, images: 66, echo: 71.1),
            Item(uid: prefix + "sag", name: "Sag T2 FSE", number: 4, images: 23),
            Item(uid: prefix + "flair", name: "Ax T2 Flair", number: 5, images: 28, echo: 149.2),
            Item(uid: prefix + "t2", name: "T2Prop", number: 6, images: 19, proto: "T2Prop"),
            Item(uid: prefix + "t1", name: "Ax T1 SE", number: 7, images: 19, echo: 18),
            Item(uid: prefix + "gre", name: "Cor 2D T2*GRE", number: 8, images: 24, echo: 10, key: prefix + "gre-curto"),
            Item(uid: prefix + "gre", name: "Cor 2D T2*GRE", number: 8, images: 24, echo: 21.5, key: prefix + "gre-longo"),
            Item(uid: prefix + "t1c", name: "Ax T1 SE +C", number: 11, images: 19, echo: 18),
            Item(uid: prefix + "eadc", name: "Exponential Apparent Diffusion Coefficient", number: 300, images: 33, proto: "ADC",
                 type: "DERIVED\\PRIMARY\\EADC\\EADC", echo: 71.1),
            Item(uid: prefix + "adc", name: "Apparent Diffusion Coefficient (mm2/s)", number: 301, images: 33, proto: "ADC",
                 type: "DERIVED\\PRIMARY\\ADC\\ADC", echo: 71.1),
        ]
    }

    // MARK: o nome

    func testTheHeaderHasTheNameOfTheSeriesAlsoWithAccents() throws {
        var file = DicomBytes()
        file.add(0x0008, 0x103E, "LO", "Ax T2 Flair")
        XCTAssertEqual(DicomHeader(bytes: file.bytes)?.seriesDescription, "Ax T2 Flair")
        // Em português, os aparelhos gravam os acentos em Latin-1.
        var accents = DicomBytes()
        accents.add(0x0008, 0x103E, "LO", raw: Array("Difus".utf8) + [0xE3] + Array("o axial".utf8))
        XCTAssertEqual(DicomHeader(bytes: accents.bytes)?.seriesDescription, "Difusão axial")
        var modern = DicomBytes()
        modern.add(0x0008, 0x103E, "LO", "Difusão axial")
        XCTAssertEqual(DicomHeader(bytes: modern.bytes)?.seriesDescription, "Difusão axial")
    }

    func testTheNameIsTheOneInTheFileAndNotTheProtocolOfTheScanner() throws {
        try onMain { h in
            try load(h, [Item(uid: "a", name: "Ax T2 Flair", number: 1), Item(uid: "b", name: nil, number: 2, proto: "t1_mprage_sag")])
            let series = try HeaderReader.series(inStudy: "study-1", database: h.context.stubDatabase)
            XCTAssertEqual(series.map(\.description), ["Ax T2 Flair", "t1_mprage_sag"], "sem o nome no arquivo, fica o que o IsiX diz")
        }
    }

    func testKOpensTheRightSequencesWhenAllHaveTheSameProtocolName() throws {
        try onMain { h in
            try load(h, brain())
            let text = try pressK(h), shown = opened(h)
            for sequence in ["flair", "dwi", "adc", "t2", "t1", "t1c", "gre-longo"] { XCTAssertTrue(shown.contains(sequence), "\(sequence): \(shown)") }
            XCTAssertFalse(shown.contains("eadc"), "o mapa exponencial não é o ADC")
            XCTAssertTrue(text.contains("Ax T2 Flair"), text)
            XCTAssertFalse(text.contains("BRAIN"), text)
        }
    }

    func testUPairsEachSequenceWithTheSameOne() throws {
        try onMain { h in
            try load(h, brain())
            try load(h, brain("antes-"), study: "antes", day: 10)
            for (now, before) in [("flair", "antes-flair"), ("t1", "antes-t1"), ("t1c", "antes-t1c"), ("adc", "antes-adc"), ("gre", "antes-gre")] {
                let plan = try CompareCommand.plan(for: SeriesPlace(study: "study-1", series: mark + now), inPrior: "antes", database: h.context.stubDatabase)
                XCTAssertEqual(plan.prior.series, mark + before)
            }
        }
    }

    func testAMapOfADCIsRecognisedByItsTrueName() throws {
        try onMain { h in
            try load(h, [Item(uid: "mapa", name: "Apparent Diffusion Coefficient (mm2/s)", number: 301, proto: "BRAIN WO/W")])
            let viewer = h.addViewer(modality: "MR", series: mark + "mapa", description: "BRAIN WO/W")
            h.addArea(viewer, 100, 100, 110, 110, mean: 900)
            try h.context.stubRun(NeuroLaudoPlugin.Command.measure, viewer: viewer)
            XCTAssertTrue(h.presenter.shown.last?.title.contains("ADC") == true, h.presenter.shown.last?.title ?? "")
        }
    }

    func testTheListOfNamesHasTheTrueOnes() throws {
        try onMain { h in
            try load(h, brain())
            try h.context.stubRun(NeuroLaudoPlugin.Command.seriesNames)
            let text = try XCTUnwrap(h.presenter.shown.last?.text)
            XCTAssertTrue(text.contains("  Ax T2 Flair (1) → FLAIR"), text)
            XCTAssertFalse(text.contains("BRAIN WO/W"), text)
        }
    }

    /// O relatório da volumetria herda do exame o nome do protocolo: sem ler o nome dele, pareceria um exame chegando.
    func testWhatNeuroLaudoStoresIsNotAnArrival() throws {
        try onMain { h in
            try load(h, [Item(uid: "t1", name: "SAG T1 MPRAGE", number: 1)])
            let report = Item(uid: "relatorio", name: "NeuroLaudo: volumetria (pesquisa)", number: 9001)
            try load(h, [report])
            var image = IsiXDatabaseImage(stubSOP: "1", series: mark + "relatorio", study: "study-1", modality: "MR")
            image.file = h.context.stubDatabase.stubImages[mark + "relatorio"]?.first?.file
            let arranger = try XCTUnwrap(h.plugin.autoOpen)
            XCTAssertEqual(arranger.arriving(IsiXImagesAdded(stubImages: [image], isComplete: true)), [])
            let other = IsiXDatabaseImage(stubSOP: "2", series: mark + "t1", study: "study-1", modality: "MR")
            XCTAssertEqual(arranger.arriving(IsiXImagesAdded(stubImages: [other], isComplete: true)), ["study-1"])
        }
    }

    // MARK: as séries partidas

    func testTheEchoReadIsTheLongest() throws {
        try onMain { h in
            try load(h, brain())
            let series = try HeaderReader.series(inStudy: "study-1", database: h.context.stubDatabase)
            let echoes = series.filter { $0.uid == mark + "gre" }
            XCTAssertEqual(echoes.count, 1, "uma série só, ainda que o IsiX a guarde em duas")
            XCTAssertEqual(echoes.first?.header?.echoTimeMS, 21.5)
            XCTAssertEqual(echoes.first?.imageCount, 24)
            try SeriesParts.open(mark + "gre", database: h.context.stubDatabase)
            XCTAssertEqual(opened(h).first, "gre-longo")
        }
    }

    /// O IsiX separa o localizador que veio dentro da série dos cortes, e junta a ele os localizadores das outras.
    func testTheLocalizerInsideASeriesIsNotTheOneRead() throws {
        try onMain { h in
            try load(h, [
                Item(uid: "osso", name: "Bone 5.0", number: 3, images: 40, type: "ORIGINAL\\PRIMARY\\LOCALIZER", echo: 0, key: "localizador", modality: "CT"),
                Item(uid: "osso", name: "Bone 5.0", number: 3, images: 33, type: "ORIGINAL\\PRIMARY\\AXIAL", echo: 0, key: "cortes", modality: "CT"),
            ], name: "TC CRANIO")
            try SeriesParts.open(mark + "osso", database: h.context.stubDatabase)
            XCTAssertEqual(opened(h).first, "cortes")
        }
    }

    /// O mesmo exame recebido duas vezes, com o nome do paciente corrigido: o IsiX guarda os dois. Vale o último que chegou.
    func testTheSameExamReceivedTwiceOpensTheLastOne() throws {
        try onMain { h in
            try load(h, [Item(uid: "t1", name: "Ax T1 SE", number: 1, key: "x-coredata://banco/Series/p98"),
                         Item(uid: "t1", name: "Ax T1 SE", number: 1, key: "x-coredata://banco/Series/p102")])
            try SeriesParts.open(mark + "t1", database: h.context.stubDatabase)
            XCTAssertEqual(opened(h).first, "x-coredata://banco/Series/p102")
        }
    }

    /// Falta de memória ou um arquivo com defeito: o IsiX mostra o alerta dele e não devolve a janela. Não conta como aberta.
    func testASeriesThatIsiXGivesUpOnIsReported() throws {
        try onMain { h in
            try load(h, brain())
            h.context.stubDatabase.stubSilentlyUnopenable = [mark + "flair"]
            let text = try pressK(h)
            XCTAssertTrue(text.contains("O IsiX não abriu: Ax T2 Flair"), text)
        }
    }

    /// Trocar a série de uma janela também precisa dizer qual das partes.
    func testSwappingAWindowNamesThePart() throws {
        try onMain { h in
            try load(h, brain())
            XCTAssertEqual(SeriesParts.id(of: mark + "gre", database: h.context.stubDatabase), mark + "gre-longo")
            XCTAssertEqual(SeriesParts.id(of: mark + "t1", database: h.context.stubDatabase), mark + "t1", "a que não foi partida, pelo identificador dela")
        }
    }
}
