import XCTest
@testable import NeuroLaudo

/// Monta um arquivo DICOM pequeno, byte a byte, para os testes do leitor de cabeçalho.
struct DicomBytes {
    var bytes: [UInt8]
    let implicit: Bool

    init(transferSyntax: String = "1.2.840.10008.1.2.1", preamble: Bool = true) {
        implicit = transferSyntax == "1.2.840.10008.1.2"
        bytes = preamble ? [UInt8](repeating: 0, count: 128) + Array("DICM".utf8) : []
        let value = Self.padded(transferSyntax, with: 0)
        bytes += Self.tag(0x0002, 0x0010) + Array("UI".utf8) + Self.u16(value.count) + value
    }

    static func u16(_ n: Int) -> [UInt8] { [UInt8(n & 0xff), UInt8((n >> 8) & 0xff)] }
    static func u32(_ n: Int) -> [UInt8] { u16(n & 0xffff) + u16((n >> 16) & 0xffff) }
    static func tag(_ group: Int, _ element: Int) -> [UInt8] { u16(group) + u16(element) }
    static func padded(_ text: String, with pad: UInt8) -> [UInt8] {
        let raw = Array(text.utf8)
        return raw.count % 2 == 0 ? raw : raw + [pad]
    }

    mutating func add(_ group: Int, _ element: Int, _ vr: String, _ text: String) {
        add(group, element, vr, raw: Self.padded(text, with: vr == "UI" ? 0 : 0x20))
    }

    mutating func add(_ group: Int, _ element: Int, _ vr: String, raw: [UInt8]) {
        bytes += Self.tag(group, element)
        if implicit {
            bytes += Self.u32(raw.count)
        } else if ["OB", "OW", "SQ", "UN", "UT"].contains(vr) {
            bytes += Array(vr.utf8) + [0, 0] + Self.u32(raw.count)
        } else {
            bytes += Array(vr.utf8) + Self.u16(raw.count)
        }
        bytes += raw
    }

    /// Uma sequência de tamanho indefinido com um item de tamanho indefinido, que tem dentro um campo com o mesmo número
    /// de um campo procurado: o leitor não pode confundi-lo com o de fora.
    mutating func addNestedSequence(_ group: Int, _ element: Int) {
        var inner = DicomBytes(transferSyntax: implicit ? "1.2.840.10008.1.2" : "1.2.840.10008.1.2.1", preamble: false)
        inner.bytes = []
        inner.add(0x0018, 0x0087, "DS", "9.9")
        bytes += Self.tag(group, element) + (implicit ? [] : Array("SQ".utf8) + [0, 0]) + Self.u32(0xffff_ffff)
        bytes += Self.tag(0xfffe, 0xe000) + Self.u32(0xffff_ffff) + inner.bytes
        bytes += Self.tag(0xfffe, 0xe00d) + Self.u32(0) + Self.tag(0xfffe, 0xe0dd) + Self.u32(0)
    }
}

final class DicomHeaderTests: XCTestCase {
    private func sample(_ syntax: String = "1.2.840.10008.1.2.1") -> DicomBytes {
        var file = DicomBytes(transferSyntax: syntax)
        file.add(0x0008, 0x0008, "CS", "ORIGINAL\\PRIMARY\\M\\ND")
        file.add(0x0008, 0x0070, "LO", "SIEMENS")
        file.addNestedSequence(0x0008, 0x1140)
        file.add(0x0009, 0x1001, "UN", raw: [1, 2, 3, 4])
        file.add(0x0018, 0x0010, "LO", "GADOLINIO")
        file.add(0x0018, 0x0015, "CS", "HEAD")
        file.add(0x0018, 0x0050, "DS", "5")
        file.add(0x0018, 0x0080, "DS", "9000")
        file.add(0x0018, 0x0081, "DS", " 81.5")
        file.add(0x0018, 0x0082, "DS", "2500")
        file.add(0x0018, 0x0087, "DS", "3")
        file.add(0x0018, 0x1040, "LO", "IV")
        file.add(0x0018, 0x1041, "DS", "0")
        file.add(0x0018, 0x1044, "DS", "7.5")
        file.add(0x0018, 0x1048, "CS", "GADAVIST")
        file.add(0x0018, 0x1210, "SH", "H60s\\H31s")
        file.add(0x0020, 0x0037, "DS", "1\\0\\0\\0\\1\\0")
        file.add(0x0020, 0x0052, "UI", "1.2.826.0.1\0")
        file.add(0x0028, 0x0010, "US", raw: [0, 1])
        return file
    }

    /// A posição, o tamanho e a inclinação dizem que faixa do corpo a imagem mostra.
    func testWhereTheImageIs() throws {
        func image(_ position: String, _ orientation: String) throws -> DicomHeader {
            var file = DicomBytes()
            file.add(0x0008, 0x0008, "CS", "ORIGINAL\\PRIMARY")
            file.add(0x0020, 0x0032, "DS", position)
            file.add(0x0020, 0x0037, "DS", orientation)
            file.add(0x0020, 0x0052, "UI", "1.2.826.0.1")
            file.addNestedSequence(0x0021, 0x1001)
            file.add(0x0028, 0x0010, "US", raw: DicomBytes.u16(301))
            file.add(0x0028, 0x0011, "US", raw: DicomBytes.u16(201))
            file.add(0x0028, 0x0030, "DS", "0.5\\0.75")
            return try XCTUnwrap(DicomHeader(bytes: file.bytes))
        }
        let sagittal = try image("-12\\-90\\110", "0\\1\\0\\0\\0\\-1")
        XCTAssertEqual(sagittal.heights?.range, -40...110)
        XCTAssertEqual(sagittal.heights?.center, 35)
        // Um axial inclinado: a altura dele é a do centro, e não a do canto.
        let axial = try XCTUnwrap(image("-75\\-60\\50", "1\\0\\0\\0\\0.8\\-0.6").heights)
        XCTAssertEqual(axial.center, 5, accuracy: 1e-9)
        XCTAssertEqual(axial.range.lowerBound, -40, accuracy: 1e-9)
        var without = sagittal
        without.position = nil
        XCTAssertNil(without.heights)
    }

    private func check(_ header: DicomHeader?, line: UInt = #line) {
        XCTAssertEqual(header?.magneticFieldT, 3, line: line)
        XCTAssertEqual(header?.contrastAgent, "GADOLINIO", line: line)
        XCTAssertEqual(header?.contrastIngredient, "GADAVIST", line: line)
        XCTAssertEqual(header?.contrastRoute, "IV", line: line)
        XCTAssertEqual(header?.contrastDose, 7.5, "o volume ou a dose, o que vier preenchido", line: line)
        XCTAssertEqual(header?.bodyPart, "HEAD", line: line)
        XCTAssertEqual(header?.sliceThicknessMM, 5, line: line)
        XCTAssertEqual(header?.repetitionTimeMS, 9000, line: line)
        XCTAssertEqual(header?.echoTimeMS, 81.5, line: line)
        XCTAssertEqual(header?.inversionTimeMS, 2500, line: line)
        XCTAssertEqual(header?.kernel, "H60s", line: line)
        XCTAssertEqual(header?.manufacturer, "SIEMENS", line: line)
        XCTAssertEqual(header?.imageType, ["ORIGINAL", "PRIMARY", "M", "ND"], line: line)
        XCTAssertEqual(header?.orientation, [1, 0, 0, 0, 1, 0], line: line)
        XCTAssertEqual(header?.frameOfReference, "1.2.826.0.1", line: line)
    }

    func testExplicitAndImplicitAndCompressed() {
        check(DicomHeader(bytes: sample().bytes))
        check(DicomHeader(bytes: sample("1.2.840.10008.1.2").bytes))
        // Imagem comprimida (JPEG 2000): o cabeçalho é igual ao comum.
        check(DicomHeader(bytes: sample("1.2.840.10008.1.2.4.90").bytes))
    }

    func testUnreadableFilesGiveNothing() {
        XCTAssertNil(DicomHeader(bytes: []))
        XCTAssertNil(DicomHeader(bytes: [UInt8](repeating: 0, count: 4000)))
        XCTAssertNil(DicomHeader(bytes: Array("isto não é DICOM".utf8)))
        // Ordem de bytes invertida e conjunto comprimido inteiro: não são lidos.
        XCTAssertNil(DicomHeader(bytes: sample("1.2.840.10008.1.2.2").bytes))
        XCTAssertNil(DicomHeader(bytes: sample("1.2.840.10008.1.2.1.99").bytes))
    }

    /// Um arquivo cortado em qualquer ponto não derruba o IsiX: devolve o que deu para ler.
    func testTruncatedAnywhereNeverCrashes() {
        let whole = sample().bytes
        for count in 0..<whole.count { _ = DicomHeader(bytes: Array(whole.prefix(count))) }
        let withoutEnd = DicomHeader(bytes: Array(whole.dropLast(40)))
        XCTAssertEqual(withoutEnd?.magneticFieldT, 3)
        XCTAssertEqual(withoutEnd?.orientation, [])
    }

    /// Bytes ao acaso depois de um começo válido: também não derrubam.
    func testGarbageNeverCrashes() {
        var generator = SystemRandomNumberGenerator()
        for _ in 0..<300 {
            var file = sample().bytes
            for _ in 0..<12 { file[Int.random(in: 132..<file.count, using: &generator)] = UInt8.random(in: 0...255, using: &generator) }
            _ = DicomHeader(bytes: file)
        }
    }

    func testPlaneFromOrientation() {
        func plane(_ v: [Double]) -> ImagePlane? {
            var header = DicomHeader()
            header.orientation = v
            return header.plane
        }
        XCTAssertEqual(plane([1, 0, 0, 0, 1, 0]), .axial)
        XCTAssertEqual(plane([1, 0, 0, 0, 0, -1]), .coronal)
        XCTAssertEqual(plane([0, 1, 0, 0, 0, -1]), .sagittal)
        // Axial inclinado ao plano órbito-meatal (20 graus) continua axial.
        XCTAssertEqual(plane([1, 0, 0, 0, 0.94, 0.34]), .axial)
        XCTAssertNil(plane([]))
        XCTAssertNil(plane([0, 0, 0, 0, 0, 0]))
    }
}
