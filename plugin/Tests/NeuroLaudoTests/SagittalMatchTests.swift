import XCTest
@testable import NeuroLaudo

/// O nível de um exame da coluna no outro, pela sobreposição dos sagitais.
final class SagittalMatchTests: XCTestCase {
    private let sides = (0..<15).map { Double($0 - 7) * 4 }

    private func find(_ now: [PlacedSlice], _ before: [PlacedSlice], isCT: Bool = false) -> SagittalMatch.Found? {
        SagittalMatch.find(Array(now[SagittalMatch.needed(of: now.count, isPrior: false)]),
                           in: Array(before[SagittalMatch.needed(of: before.count, isPrior: true)]), isCT: isCT)
    }

    /// A mesa em outro lugar, o campo centrado em outra altura, outro tamanho de pixel, outro brilho e ruído.
    func testFindsWhereThePatientIsInThreeDirections() throws {
        let now = SpinePhantom(noise: 40).sagittal(sides: sides, center: (0, 0))
        for shift in [Vec3(x: 5, y: -12, z: 64), Vec3(x: -6, y: 9, z: -37), Vec3(x: 0, y: 0, z: 0)] {
            let before = SpinePhantom(table: shift, gain: 0.4, noise: 20)
                .sagittal(sides: sides.map { $0 + shift.x + 3 }, center: (shift.y + 6, shift.z + 18), size: 104, spacing: 1.9)
            let found = try XCTUnwrap(find(now, before))
            XCTAssertTrue(found.isCertain, "semelhança \(found.score), folga \(found.margin)")
            XCTAssertEqual(found.shift.z, shift.z, accuracy: 2)
            XCTAssertEqual(found.shift.y, shift.y, accuracy: 3)
            XCTAssertEqual(found.shift.x, shift.x, accuracy: 2.5)
        }
    }

    /// Campo grande, com mais ar do que corpo: o ruído fraco do ar não pode servir de medida do brilho, nem contar como imagem.
    func testFaintNoiseInTheAirDoesNotMatter() throws {
        func score(noise: Float) throws -> Double {
            let now = SpinePhantom(noise: noise).sagittal(sides: sides, center: (0, 0), size: 230, spacing: 1.8), shift = Vec3(x: 0, y: -12, z: 64)
            let before = SpinePhantom(table: shift, gain: 2, noise: 2 * noise).sagittal(sides: sides, center: (shift.y + 20, shift.z + 18), size: 220, spacing: 1.9)
            let found = try XCTUnwrap(find(now, before))
            XCTAssertEqual(found.shift.z, shift.z, accuracy: 2)
            return found.score
        }
        XCTAssertEqual(try score(noise: 5), try score(noise: 0), accuracy: 0.05)
    }

    /// Na torácica as vértebras se repetem. Se nada diz qual é qual, vale o centro dos dois campos, e sem certeza.
    func testRepeatedVertebraeAreNotCertain() throws {
        let now = SpinePhantom.regular(-330).sagittal(sides: sides, center: (0, 0))
        let before = SpinePhantom.regular(-323).sagittal(sides: sides, center: (0, 40))
        let found = try XCTUnwrap(find(now, before))
        XCTAssertFalse(found.isCertain)
        XCTAssertLessThanOrEqual(abs(found.shift.z - 40), 32)
    }

    func testAnotherSpineIsNotCertain() throws {
        let now = SpinePhantom(noise: 60).sagittal(sides: sides, center: (0, 0))
        let other = SpinePhantom(discs: [-101, -78, -58, -30, -9, 13, 30, 44, 63, 79, 97, 116], curve: (-14, 38, -10), noise: 60).sagittal(sides: sides, center: (0, 0))
        XCTAssertNotEqual(find(now, other)?.isCertain, true)
    }

    func testWithoutSagittalImagesThereIsNoAnswer() {
        let now = SpinePhantom().sagittal(sides: sides, center: (0, 0))
        XCTAssertNil(find(now, []))
        var axial = now
        for index in axial.indices { axial[index].header.orientation = [1, 0, 0, 0, 1, 0] }
        XCTAssertNil(find(now, axial))
        var empty = now
        for index in empty.indices { empty[index].pixels = [Float](repeating: 0, count: empty[index].pixels.count) }
        XCTAssertNil(find(now, empty))
    }

    func testOnlyTheMiddleSlicesAreRead() {
        XCTAssertEqual(SagittalMatch.needed(of: 15, isPrior: false), 6..<9)
        XCTAssertEqual(SagittalMatch.needed(of: 15, isPrior: true), 2..<13)
        XCTAssertEqual(SagittalMatch.needed(of: 5, isPrior: true), 0..<5)
        XCTAssertEqual(SagittalMatch.needed(of: 1, isPrior: false), 0..<1)
        XCTAssertTrue(SagittalMatch.needed(of: 0, isPrior: true).isEmpty)
    }

    // MARK: que séries comparar

    /// Um sagital com o campo nestas alturas, ou um axial que cobre esta faixa.
    private func series(_ uid: String, _ name: String, _ range: ClosedRange<Double>, _ plane: ImagePlane = .sagittal, images: Int = 15, frame: String? = nil) -> SeriesInfo {
        var header = DicomHeader()
        header.orientation = plane == .sagittal ? [0, 1, 0, 0, 0, -1] : [1, 0, 0, 0, 1, 0]
        (header.rows, header.columns, header.rowSpacingMM, header.columnSpacingMM) = (101, 101, (range.upperBound - range.lowerBound) / 100, 2)
        header.position = Vec3(x: 0, y: -100, z: range.upperBound)
        header.frameOfReference = frame
        return SeriesInfo(uid: uid, description: name, modality: "MR", imageCount: images, seriesNumber: nil, header: header, coverage: range)
    }

    private func sagittals(_ current: SeriesInfo, _ height: Double?, _ own: [SeriesInfo], _ other: [SeriesInfo]) -> [String]? {
        SagittalMatch.sagittals(for: current, at: height, in: own, and: other).map { [$0.own.uid] + $0.other.map(\.uid) }
    }

    /// Neuroeixo em três partes: o sagital do trecho do corte, e no outro exame a mesma parte primeiro.
    func testTheSagittalOfTheSameStretchIsUsed() {
        let axial = series("ax", "AX T2", -30...60, .axial)
        let own = [series("c", "SAG T2", 150...400), series("t", "SAG T2", -60...190), series("l", "SAG T2", -270 ... -20), series("t1", "SAG T1", -60...190), axial]
        let other = [series("L", "SAG T2", -300 ... -50), series("C", "SAG T2", 120...370), series("T", "SAG T2", -90...160)]
        XCTAssertEqual(sagittals(axial, 20, own, other), ["t", "T", "L", "C"])
        XCTAssertEqual(sagittals(axial, -45, own, other), ["l", "L", "T", "C"], "nos dois campos: o de centro mais perto")
        XCTAssertEqual(sagittals(axial, 160, own, other), ["t", "T", "L", "C"])
        XCTAssertEqual(sagittals(axial, 390, own, other)?.first, "c")
        XCTAssertNil(sagittals(axial, 600, own, other), "nenhum sagital passa por ali")
        XCTAssertEqual(sagittals(axial, 20, own, [series("x", "OUTRO SAG T2", 0...300), series("u", "SAG T2", -100...150)])?[1], "u", "partes em outro número: o mesmo nome")
    }

    func testSagittalsOfTheSameKindAndCoordinates() {
        let axial = series("ax", "AX T2", -30...60, .axial, frame: "1")
        let stir = series("stir", "SAG STIR", -100...100, frame: "1"), t1 = series("t1", "SAG T1", -100...100, frame: "1")
        let counting = series("conta", "SAG T2 COUNTING", -100...100, frame: "1"), short = series("poucos", "SAG T2", -100...100, images: 2, frame: "1")
        XCTAssertEqual(sagittals(axial, 0, [counting, short, t1, stir], [t1, counting, stir]), ["stir", "stir"])
        XCTAssertEqual(sagittals(axial, 0, [stir, t1], [t1]), ["t1", "t1"])
        XCTAssertNil(sagittals(axial, 0, [stir], [t1]), "o mesmo tipo nos dois exames")
        // O paciente saiu da mesa no meio do exame: as alturas do sagital não valem para o axial.
        XCTAssertNil(sagittals(axial, 0, [series("s", "SAG T2", -100...100, frame: "2")], [series("s2", "SAG T2", -100...100, frame: "9")]))
        XCTAssertEqual(sagittals(axial, 0, [series("s", "SAG T2", -100...100)], [series("s2", "SAG T2", -100...100, frame: "9")]), ["s", "s2"], "sem o referencial, vale")
    }

    /// Na TC a escala de cinza é a mesma em todos os filtros: osso com osso e, sem isso, osso com partes moles.
    func testCTSagittalsOfAnyKernel() {
        func ct(_ uid: String, _ name: String, _ range: ClosedRange<Double> = -100...100, _ plane: ImagePlane = .sagittal, images: Int = 40) -> SeriesInfo {
            var made = series(uid, name, range, plane, images: images)
            made.modality = "CT"
            return made
        }
        let axial = ct("ax", "AX OSSO", -90...90, .axial), bone = ct("osso", "SAG OSSO"), soft = ct("moles", "SAG PARTES MOLES")
        XCTAssertEqual(sagittals(axial, 0, [soft, bone, axial], [soft, bone]), ["osso", "osso"])
        XCTAssertEqual(sagittals(axial, 0, [bone], [soft]), ["osso", "moles"])
        XCTAssertNil(sagittals(axial, 0, [bone], [series("rm", "SAG T2", -100...100)]), "TC com RM, não")
        XCTAssertNil(sagittals(axial, 0, [ct("topo", "TOPOGRAMA", images: 1)], [soft]))
    }

    /// O último corte de um bloco pode passar um pouco do campo do sagital: o deslocamento vale ali também.
    func testASliceJustOutsideTheSagittalField() {
        let axial = series("ax", "AX T2", 60...120, .axial), own = [series("s", "SAG T2", -100...100)]
        XCTAssertEqual(sagittals(axial, 118, own, own), ["s", "s"])
        XCTAssertNil(sagittals(axial, 140, own, own))
    }

    func testTheEquivalentBlockCoversTheSameStretch() {
        let now = series("ax", "AX T2", -90...95, .axial, images: 38)
        let lower = series("baixo", "AX T2 LOWER", -127 ... -27, .axial, images: 26), upper = series("cima", "AX T2 UPPER", -32...58, .axial, images: 19)
        let sagittal = series("sag", "SAG T2", -150...80, images: 60), prior = [lower, upper, sagittal]
        func pick(_ stretch: ClosedRange<Double>?, _ list: [SeriesInfo]) -> String? { PriorStudies.counterpart(of: now, in: list, covering: stretch)?.uid }
        XCTAssertEqual(pick(nil, prior), "baixo", "sem saber o trecho, o de mais cortes")
        XCTAssertEqual(pick(33...33, prior), "cima")
        XCTAssertEqual(pick(-92 ... -92, prior), "baixo")
        XCTAssertEqual(pick(70...70, prior), "cima", "fora dos dois: o mais perto")
        XCTAssertEqual(pick(-30...60, prior), "cima")
        // Os dois cobrem: vale o nome igual, mesmo com menos cortes.
        XCTAssertEqual(pick(-60 ... -60, prior + [series("igual", "AX T2", -100...50, .axial, images: 12)]), "igual")
        // O nome igual não basta se o trecho é outro.
        XCTAssertEqual(pick(33...33, [upper, series("igual", "AX T2", -150 ... -60, .axial, images: 40)]), "cima")
        var unknown = lower
        unknown.coverage = nil
        XCTAssertEqual(pick(33...33, [unknown, upper]), "cima")
    }

    // MARK: o arquivo de um corte

    private func small(_ syntax: String = "1.2.840.10008.1.2.1", samples: Int = 1, bits: Int = 16, isSigned: Bool = true, rescale: (String, String)? = nil,
                       position: String? = "-1\\-2\\3", data: [UInt8]) -> [UInt8] {
        var file = DicomBytes(transferSyntax: syntax)
        if let position { file.add(0x0020, 0x0032, "DS", position) }
        file.add(0x0020, 0x0037, "DS", "1\\0\\0\\0\\1\\0")
        file.add(0x0028, 0x0002, "US", raw: DicomBytes.u16(samples))
        file.add(0x0028, 0x0010, "US", raw: DicomBytes.u16(2))
        file.add(0x0028, 0x0011, "US", raw: DicomBytes.u16(3))
        file.add(0x0028, 0x0030, "DS", "0.5\\0.25")
        file.add(0x0028, 0x0100, "US", raw: DicomBytes.u16(bits))
        file.add(0x0028, 0x0103, "US", raw: DicomBytes.u16(isSigned ? 1 : 0))
        if let rescale {
            file.add(0x0028, 0x1052, "DS", rescale.0)
            file.add(0x0028, 0x1053, "DS", rescale.1)
        }
        file.add(0x7fe0, 0x0010, "OW", raw: data)
        return file.bytes
    }

    private func words(_ values: [Int]) -> [UInt8] { values.flatMap { DicomBytes.u16($0 & 0xffff) } }

    func testReadsThePixelsAndThePlaceOfASlice() throws {
        let values = [0, 1, 300, -5, 1000, -1024]
        for syntax in ["1.2.840.10008.1.2.1", "1.2.840.10008.1.2"] {
            let slice = try XCTUnwrap(PlacedSlice(file: small(syntax, data: words(values))))
            XCTAssertEqual(slice.pixels, values.map(Float.init))
            XCTAssertEqual(slice.header.center, Vec3(x: -0.75, y: -1.75, z: 3))
        }
        XCTAssertEqual(PlacedSlice(file: small(isSigned: false, data: words([0, 1, 300, 65531, 1000, 2])))?.pixels, [0, 1, 300, 65531, 1000, 2])
        XCTAssertEqual(PlacedSlice(file: small(rescale: ("-1024", "2"), data: words([0, 512, 1000, 0, 1, 2])))?.pixels, [-1024, 0, 976, -1024, -1022, -1020])
        XCTAssertEqual(PlacedSlice(file: small(bits: 8, isSigned: false, data: [0, 1, 2, 253, 254, 255]))?.pixels, [0, 1, 2, 253, 254, 255])
        XCTAssertEqual(PlacedSlice(file: small(bits: 8, data: [0, 1, 2, 253, 254, 255]))?.pixels, [0, 1, 2, -3, -2, -1])
    }

    func testCompressedColoredOrBrokenFilesAreRefused() {
        XCTAssertNil(PlacedSlice(file: small(samples: 3, data: words([0, 1, 2, 3, 4, 5]))))
        XCTAssertNil(PlacedSlice(file: small(data: words([0, 1, 2]))), "imagem cortada")
        XCTAssertNil(PlacedSlice(file: small(position: nil, data: words([0, 1, 2, 3, 4, 5]))), "sem o lugar")
        XCTAssertNil(PlacedSlice(file: Array(small(data: words([0, 1, 2, 3, 4, 5])).dropLast(20))))
        XCTAssertNil(PlacedSlice(file: []))
        // Diz que está comprimido, mas o que vem não é uma imagem (as de verdade: CompressedImageTests).
        var file = DicomBytes(transferSyntax: "1.2.840.10008.1.2.4.70")
        file.bytes = Array(small("1.2.840.10008.1.2.4.70", data: []).dropLast(12))
        func item(_ element: Int, _ value: [UInt8]) { file.bytes += DicomBytes.tag(0xfffe, element) + DicomBytes.u32(value.count) + value }
        file.bytes += DicomBytes.tag(0x7fe0, 0x0010)
        file.bytes += Array("OB".utf8) + [UInt8](repeating: 0, count: 2)
        file.bytes += DicomBytes.u32(0xffff_ffff)
        item(0xe000, [])
        item(0xe000, [1, 2, 3, 4])
        item(0xe0dd, [])
        XCTAssertNil(PlacedSlice(file: file.bytes))
    }

    func testTheFileOfTheTestsIsReadBack() throws {
        let slice = SpinePhantom().sagittal(sides: [3], center: (5, -20), size: 24, spacing: 6)[0], back = try XCTUnwrap(PlacedSlice(file: slice.file()))
        XCTAssertEqual(back.pixels, slice.pixels.map { $0.rounded() })
        XCTAssertEqual(back.header.plane, .sagittal)
        XCTAssertEqual(try XCTUnwrap(back.header.center).z, -20, accuracy: 0.01)
    }
}
