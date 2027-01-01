//  Arquivos comprimidos em JPEG sem perda por dois programas independentes (DCMTK e GDCM), com a mesma imagem de fórmula conhecida. E em
//  JPEG 2000 (OpenJPEG): quem os lê é o macOS, que devolve só 256 tons; aqui, uma imitação dele.

import Foundation
import XCTest
@testable import NeuroLaudo

final class CompressedImageTests: XCTestCase {
    private func file(_ text: String) -> [UInt8] { [UInt8](Data(base64Encoded: text.filter { !$0.isWhitespace }) ?? Data()) }

    /// 14 linhas e 11 colunas.
    private let image: [Float] = (0..<14).flatMap { row in (0..<11).map { column in Float((row * 37 + column * column * 5) % 1500) } }

    func testEveryProgramAndPredictor() throws {
        for text in [dcmtkFirst, dcmtkSixth, pieces] {
            let slice = try XCTUnwrap(PlacedSlice(file: file(text)))
            XCTAssertEqual([slice.header.rows, slice.header.columns], [14, 11])
            XCTAssertEqual(slice.header.position, Vec3(x: 3, y: -20, z: 40))
            XCTAssertEqual(slice.pixels, image)
        }
    }

    /// Na TC os valores têm sinal, e o cabeçalho os passa a unidades Hounsfield.
    func testSignedValues() throws {
        for text in [dcmtkSigned, gdcmSigned] {
            XCTAssertEqual(try XCTUnwrap(PlacedSlice(file: file(text))).pixels, image.map { ($0 - 700) * 2 - 24 })
        }
    }

    /// Um arquivo que chegou pela metade não pode virar uma imagem com um pedaço inventado.
    func testCutFilesAreRefused() {
        let whole = file(dcmtkFirst)
        for cut in [1, 2, 9, 12, 20, 60, 150, 300] { XCTAssertNil(PlacedSlice(file: Array(whole.dropLast(cut + 8)))?.pixels, "\(cut) bytes a menos") }
    }

    /// Bytes trocados pelo arquivo todo: nenhum pode derrubar o programa.
    func testDamagedFilesNeverCrash() {
        for (text, value) in [(dcmtkFirst, UInt8(0xff)), (dcmtkSixth, 0), (gdcmSigned, 0x7f)] {
            let whole = file(text)
            for at in stride(from: 133, to: whole.count, by: 5) {
                var damaged = whole
                damaged[at] = value
                if let slice = PlacedSlice(file: damaged) { XCTAssertEqual(slice.pixels.count, slice.header.rows * slice.header.columns) }
            }
        }
    }

    // MARK: JPEG 2000

    /// 40 linhas e 33 colunas, de 0 a 1164.
    private let ramp: [Int] = (0..<40).flatMap { row in (0..<33).map { column in 20 * row + 12 * column } }

    /// O que o macOS devolve (conferido no Mac): os 8 bits de cima, arredondados, do menor valor possível para o maior.
    private func macOS(_ values: [Int], lost: Int, lowest: Int, rows: Int = 40) -> JPEG2000.Reader {
        let shades = JPEG2000.Shades(rows: rows, columns: 33, values: values.map { UInt8(Int((Double($0 - lowest) / Double(1 << lost)).rounded())) })
        return { _ in shades }
    }

    func testJPEG2000ComesBackInTheOriginalScale() throws {
        let slice = try XCTUnwrap(PlacedSlice(file: file(j2kUnsigned), jpeg2000: macOS(ramp, lost: 4, lowest: 0)))
        XCTAssertEqual([slice.header.rows, slice.header.columns], [40, 33])
        for (found, value) in zip(slice.pixels, ramp) { XCTAssertEqual(found, Float(value), accuracy: 8) }
    }

    /// Na TC, com sinal: 32 valores por tom, e o cabeçalho os passa a unidades Hounsfield.
    func testSignedJPEG2000() throws {
        let signed = ramp.map { $0 - 700 }
        let slice = try XCTUnwrap(PlacedSlice(file: file(j2kSigned), jpeg2000: macOS(signed, lost: 5, lowest: -4096)))
        for (found, value) in zip(slice.pixels, signed) { XCTAssertEqual(found, Float(value * 2 - 24), accuracy: 32) }
    }

    func testJPEG2000IsRefusedWhenItCannotBeTrusted() {
        let whole = file(j2kUnsigned)
        XCTAssertNil(PlacedSlice(file: whole), "sem quem o leia")
        XCTAssertNil(PlacedSlice(file: whole, jpeg2000: { _ in nil }), "o macOS não conseguiu ler")
        XCTAssertNil(PlacedSlice(file: whole, jpeg2000: macOS(ramp, lost: 4, lowest: 0, rows: 39)), "outro tamanho")
        for cut in 1..<760 { XCTAssertNil(PlacedSlice(file: Array(whole.dropLast(cut)), jpeg2000: { _ in nil })) }
    }

    /// Na TC, 256 tons em 16 bits são degraus de 256 HU: sobra o osso, e colunas de pacientes diferentes podem parecer a mesma.
    func testCoarseCTIsRefused() throws {
        func deep(_ text: String) throws -> [UInt8] {
            var bytes = file(text)
            let start = try XCTUnwrap(bytes.indices.first { bytes[$0...].starts(with: [0xff, 0x4f, 0xff, 0x51]) })
            bytes[start + 42] |= 0x0f
            return bytes
        }
        let reader = macOS(ramp, lost: 8, lowest: 0)
        XCTAssertNil(PlacedSlice(file: try deep(j2kSigned), jpeg2000: reader))
        XCTAssertNotNil(PlacedSlice(file: try deep(j2kUnsigned), jpeg2000: reader), "na RM, poucos tons bastam")
    }

    /// Os bytes que o macOS recebe são os da imagem, sem o resto do arquivo.
    func testTheReaderGetsOnlyTheImage() {
        let seen = Seen()
        _ = PlacedSlice(file: file(j2kUnsigned), jpeg2000: { seen.bytes = $0; return nil })
        XCTAssertEqual(Array(seen.bytes.prefix(4)), [0xff, 0x4f, 0xff, 0x51])
        XCTAssertTrue(seen.bytes.suffix(3).contains(0xd9))
    }

    private final class Seen: @unchecked Sendable { var bytes: [UInt8] = [] }

    private let j2kUnsigned = """
        AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
        AAAAAAAAAAAAAAAAAAAABESUNNAgAAAFVMBADQAAAAAgABAE9CAAACAAAAAAECAAIAVUkaADEuMi44NDAuMTAwMDguNS4xLjQuMS4xLjQAAgADAFVJQAAxLjIuODI2LjAuMS4zNjgwMDQzLjguNDk4
        LjE0OTUyMDA2MTQ4NjE0OTA5ODQ2MDk2MjYwNjg5Nzc0MDk0OTYwAgAQAFVJFgAxLjIuODQwLjEwMDA4LjEuMi40LjkwAgASAFVJHAAxLjIuODI2LjAuMS4zNjgwMDQzLjguNDk4LjEAAgATAFNIDg
        BQWURJQ09NIDMuMC4yIAgAFgBVSRoAMS4yLjg0MC4xMDAwOC41LjEuNC4xLjEuNAAIABgAVUlAADEuMi44MjYuMC4xLjM2ODAwNDMuOC40OTguMTQ5NTIwMDYxNDg2MTQ5MDk4NDYwOTYyNjA2ODk3
        NzQwOTQ5NjAIAGAAQ1MCAE1SEAAQAFBOCABGQU5UT01BICAAMgBEUw4AMy4wXC0yMC4wXDQwLjAgADcARFMYADAuMFwxLjBcMC4wXDAuMFwwLjBcLTEuMCgAAgBVUwIAAQAoAAQAQ1MMAE1PTk9DSF
        JPTUUyICgAEABVUwIAKAAoABEAVVMCACEAKAAwAERTCAAyLjBcMi4wICgAAAFVUwIAEAAoAAEBVVMCAAwAKAACAVVTAgALACgAAwFVUwIAAADgfxAAT0IAAP/////+/wDgBAAAAAAAAAD+/wDgwgAA
        AP9P/1EAKQAAAAAAIQAAACgAAAAAAAAAAAAAACEAAAAoAAAAAAAAAAAAAQsBAf9SAAwAAAABAAUEBAAB/1wAE0BgaGhwaGhwaGhwaGhwaGhw/2QAJQABQ3JlYXRlZCBieSBPcGVuSlBFRyB2ZXJzaW
        9uIDIuNS4y/5AACgAAAAAASQAB/5Pf4CAHg01mnJjQK6AHyAgIf6AHyAwMFx+gPtBwK13CZdP/f6AfUDhz1z29QYBHoA+cSLL2KcF4fUoSD//Z/v/d4AAAAAA=
        """

    private let j2kSigned = """
        AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
        AAAAAAAAAAAAAAAAAAAABESUNNAgAAAFVMBADQAAAAAgABAE9CAAACAAAAAAECAAIAVUkaADEuMi44NDAuMTAwMDguNS4xLjQuMS4xLjIAAgADAFVJQAAxLjIuODI2LjAuMS4zNjgwMDQzLjguNDk4
        LjcwOTY4ODE3OTI5NDE0ODA2ODUxOTA5NDIyOTA4NDU5NTM3Mzk0AgAQAFVJFgAxLjIuODQwLjEwMDA4LjEuMi40LjkwAgASAFVJHAAxLjIuODI2LjAuMS4zNjgwMDQzLjguNDk4LjEAAgATAFNIDg
        BQWURJQ09NIDMuMC4yIAgAFgBVSRoAMS4yLjg0MC4xMDAwOC41LjEuNC4xLjEuMgAIABgAVUlAADEuMi44MjYuMC4xLjM2ODAwNDMuOC40OTguNzA5Njg4MTc5Mjk0MTQ4MDY4NTE5MDk0MjI5MDg0
        NTk1MzczOTQIAGAAQ1MCAENUEAAQAFBOCABGQU5UT01BICAAMgBEUw4AMy4wXC0yMC4wXDQwLjAgADcARFMYADAuMFwxLjBcMC4wXDAuMFwwLjBcLTEuMCgAAgBVUwIAAQAoAAQAQ1MMAE1PTk9DSF
        JPTUUyICgAEABVUwIAKAAoABEAVVMCACEAKAAwAERTCAAyLjBcMi4wICgAAAFVUwIAEAAoAAEBVVMCAA0AKAACAVVTAgAMACgAAwFVUwIAAQAoAFIQRFMGAC0yNC4wICgAUxBEUwQAMi4wIOB/EABP
        QgAA//////7/AOAEAAAAAAAAAP7/AODAAAAA/0//UQApAAAAAAAhAAAAKAAAAAAAAAAAAAAAIQAAACgAAAAAAAAAAAABjAEB/1IADAAAAAEABQQEAAH/XAATQGhwcHhwcHhwcHhwcHhwcHj/ZAAlAA
        FDcmVhdGVkIGJ5IE9wZW5KUEVHIHZlcnNpb24gMi41LjL/kAAKAAAAAABHAAH/k8P2BgejaCNSEKAD5AQIf6AD5AYMFx+gH2g4K13CZdP/f6APqBxz1z29QYBHoAfOJLL2KcF4fUoSD//Z/v/d4AAA
        AAA=
        """

    private let dcmtkFirst = """
        AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
        AAAAAAAAAAAAAAAAAAAABESUNNAgAAAFVMBACYAAAAAgABAE9CAAACAAAAAAECAAIAVUkaADEuMi44NDAuMTAwMDguNS4xLjQuMS4xLjQAAgADAFVJBgAyLjI1LjICABAAVUkWADEuMi44NDAuMTAw
        MDguMS4yLjQuNzACABIAVUkcADEuMi4yNzYuMC43MjMwMDEwLjMuMC4zLjYuNwACABMAU0gQAE9GRklTX0RDTVRLXzM2NyAIABYAVUkaADEuMi44NDAuMTAwMDguNS4xLjQuMS4xLjQACAAYAFVJBg
        AyLjI1LjIIAGAAQ1MCAE1SCAARIVNUWgBMb3NzbGVzcyBKUEVHIGNvbXByZXNzaW9uLCBzZWxlY3Rpb24gdmFsdWUgMSwgcG9pbnQgdHJhbnNmb3JtIDAsIGNvbXByZXNzaW9uIHJhdGlvIDEuMzUw
        OSAQABAAUE4IAEZBTlRPTUEgEAAgAExPAgBYIBgAUABEUwQANC4wICAADQBVSQYAMi4yNS4zIAAOAFVJBgAyLjI1LjQgABMASVMCADEgIAAyAERTDgAzLjBcLTIwLjBcNDAuMCAANwBEUxgAMC4wXD
        EuMFwwLjBcMC4wXDAuMFwtMS4wKAACAFVTAgABACgABABDUwwATU9OT0NIUk9NRTIgKAAQAFVTAgAOACgAEQBVUwIACwAoADAARFMIADIuMFwyLjAgKAAAAVVTAgAQACgAAQFVUwIADAAoAAIBVVMC
        AAsAKAADAVVTAgAAAOB/EABPQgAA//////7/AOAEAAAAAAAAAP7/AODkAAAA/9j/4AAQSkZJRgABAQAAAQABAAD/wwALEAAOAAsBAREA/8QAGQABAQADAQAAAAAAAAAAAAAABwYDBAUQ/9oACAEBAA
        EAAPZd/s0dbboKWqr9Ll3+zR1tugpaqv0uXf7NHW26Clqq/S5d/s0dbboKWqr9Ll3+zR1tugpaqv0uXf7NHW26Clqq/S5d/s0dbboKWqr9Ll3+zR1tugpaqv0uXf7NHW26Clqq/S5d/s0dbboKWqr9
        Ll3+zR1tugpaqv0uXf7NHW26Clqq/S5d/s0dbboKWqr9Ll3+zR1tugpaqv8A///Z/v/d4AAAAAA=
        """

    private let dcmtkSixth = """
        AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
        AAAAAAAAAAAAAAAAAAAABESUNNAgAAAFVMBACYAAAAAgABAE9CAAACAAAAAAECAAIAVUkaADEuMi44NDAuMTAwMDguNS4xLjQuMS4xLjQAAgADAFVJBgAyLjI1LjICABAAVUkWADEuMi44NDAuMTAw
        MDguMS4yLjQuNTcCABIAVUkcADEuMi4yNzYuMC43MjMwMDEwLjMuMC4zLjYuNwACABMAU0gQAE9GRklTX0RDTVRLXzM2NyAIABYAVUkaADEuMi44NDAuMTAwMDguNS4xLjQuMS4xLjQACAAYAFVJBg
        AyLjI1LjIIAGAAQ1MCAE1SCAARIVNUWgBMb3NzbGVzcyBKUEVHIGNvbXByZXNzaW9uLCBzZWxlY3Rpb24gdmFsdWUgNiwgcG9pbnQgdHJhbnNmb3JtIDAsIGNvbXByZXNzaW9uIHJhdGlvIDEuNTg3
        NiAQABAAUE4IAEZBTlRPTUEgEAAgAExPAgBYIBgAUABEUwQANC4wICAADQBVSQYAMi4yNS4zIAAOAFVJBgAyLjI1LjQgABMASVMCADEgIAAyAERTDgAzLjBcLTIwLjBcNDAuMCAANwBEUxgAMC4wXD
        EuMFwwLjBcMC4wXDAuMFwtMS4wKAACAFVTAgABACgABABDUwwATU9OT0NIUk9NRTIgKAAQAFVTAgAOACgAEQBVUwIACwAoADAARFMIADIuMFwyLjAgKAAAAVVTAgAQACgAAQFVUwIADAAoAAIBVVMC
        AAsAKAADAVVTAgAAAOB/EABPQgAA//////7/AOAEAAAAAAAAAP7/AODCAAAA/9j/4AAQSkZJRgABAQAAAQABAAD/wwALEAAOAAsBAREA/8QAGQABAQEAAwAAAAAAAAAAAAAABQYHAwQQ/9oACAEBAA
        YAAPcvfZo6230HS9V1+lTTTTTTTTTTpU0000000006VNNNNNNNNNOlTTTTTTTTTTpU0000000006VNNNNNNNNNOlTTTTTTTTTTpU0000000006VNNNNNNNNNOlTTTTTTTTTTpU0000000006VNNNNN
        NNNNOlTTTTTTTTTT/9n+/93gAAAAAA==
        """

    private let pieces = """
        AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
        AAAAAAAAAAAAAAAAAAAABESUNNAgAAAFVMBACYAAAAAgABAE9CAAACAAAAAAECAAIAVUkaADEuMi44NDAuMTAwMDguNS4xLjQuMS4xLjQAAgADAFVJBgAyLjI1LjICABAAVUkWADEuMi44NDAuMTAw
        MDguMS4yLjQuNzACABIAVUkcADEuMi4yNzYuMC43MjMwMDEwLjMuMC4zLjYuNwACABMAU0gQAE9GRklTX0RDTVRLXzM2NyAIABYAVUkaADEuMi44NDAuMTAwMDguNS4xLjQuMS4xLjQACAAYAFVJBg
        AyLjI1LjIIAGAAQ1MCAE1SCAARIVNUWgBMb3NzbGVzcyBKUEVHIGNvbXByZXNzaW9uLCBzZWxlY3Rpb24gdmFsdWUgMSwgcG9pbnQgdHJhbnNmb3JtIDAsIGNvbXByZXNzaW9uIHJhdGlvIDEuMzUw
        OSAQABAAUE4IAEZBTlRPTUEgEAAgAExPAgBYIBgAUABEUwQANC4wICAADQBVSQYAMi4yNS4zIAAOAFVJBgAyLjI1LjQgABMASVMCADEgIAAyAERTDgAzLjBcLTIwLjBcNDAuMCAANwBEUxgAMC4wXD
        EuMFwwLjBcMC4wXDAuMFwtMS4wKAACAFVTAgABACgABABDUwwATU9OT0NIUk9NRTIgKAAQAFVTAgAOACgAEQBVUwIACwAoADAARFMIADIuMFwyLjAgKAAAAVVTAgAQACgAAQFVUwIADAAoAAIBVVMC
        AAsAKAADAVVTAgAAAOB/EABPQgAA//////7/AOAAAAAA/v8A4EwAAAD/2P/gABBKRklGAAEBAAABAAEAAP/DAAsQAA4ACwEBEQD/xAAZAAEBAAMBAAAAAAAAAAAAAAAHBgMEBRD/2gAIAQEAAQAA9l
        3+zR1t/v8A4EwAAAC6Clqq/S5d/s0dbboKWqr9Ll3+zR1tugpaqv0uXf7NHW26Clqq/S5d/s0dbboKWqr9Ll3+zR1tugpaqv0uXf7NHW26Clqq/S5d/s0d/v8A4EwAAABtugpaqv0uXf7NHW26Clqq
        /S5d/s0dbboKWqr9Ll3+zR1tugpaqv0uXf7NHW26Clqq/S5d/s0dbboKWqr9Ll3+zR1tugpaqv8A///Z/v/d4AAAAAD+/93gAAAAAA==
        """

    private let dcmtkSigned = """
        AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
        AAAAAAAAAAAAAAAAAAAABESUNNAgAAAFVMBACYAAAAAgABAE9CAAACAAAAAAECAAIAVUkaADEuMi44NDAuMTAwMDguNS4xLjQuMS4xLjIAAgADAFVJBgAyLjI1LjECABAAVUkWADEuMi44NDAuMTAw
        MDguMS4yLjQuNzACABIAVUkcADEuMi4yNzYuMC43MjMwMDEwLjMuMC4zLjYuNwACABMAU0gQAE9GRklTX0RDTVRLXzM2NyAIABYAVUkaADEuMi44NDAuMTAwMDguNS4xLjQuMS4xLjIACAAYAFVJBg
        AyLjI1LjEIAGAAQ1MCAENUCAARIVNUWgBMb3NzbGVzcyBKUEVHIGNvbXByZXNzaW9uLCBzZWxlY3Rpb24gdmFsdWUgMSwgcG9pbnQgdHJhbnNmb3JtIDAsIGNvbXByZXNzaW9uIHJhdGlvIDEuMzM5
        MSAQABAAUE4IAEZBTlRPTUEgEAAgAExPAgBYIBgAUABEUwQANC4wICAADQBVSQYAMi4yNS4zIAAOAFVJBgAyLjI1LjQgABMASVMCADEgIAAyAERTDgAzLjBcLTIwLjBcNDAuMCAANwBEUxgAMC4wXD
        EuMFwwLjBcMC4wXDAuMFwtMS4wKAACAFVTAgABACgABABDUwwATU9OT0NIUk9NRTIgKAAQAFVTAgAOACgAEQBVUwIACwAoADAARFMIADIuMFwyLjAgKAAAAVVTAgAQACgAAQFVUwIAEAAoAAIBVVMC
        AA8AKAADAVVTAgABACgAUhBEUwQALTI0ICgAUxBEUwIAMiDgfxAAT0IAAP/////+/wDgBAAAAAAAAAD+/wDg5gAAAP/Y/+AAEEpGSUYAAQEAAAEAAQAA/8MACxAADgALAQERAP/EABkAAQEAAwEAAA
        AAAAAAAAAAAAcGAwQFD//aAAgBAQABAAD31Ey7/Zo623QUtVX6XLv9mjrbdBS1Vfpcu/2aOtt0FLVV+ly7/Zo623QUtVX6XLv9mjrbdBS1Vfpcu/2aOtt0FLVV+ly7/Zo623QUtVX6XLv9mjrbdBS1
        Vfpcu/2aOtt0FLVV+ly7/Zo623QUtVX6XLv9mjrbdBS1Vfpcu/2aOtt0FLVV+ly7/Zo623QUtVX6XLv9mjrbdBS1Vf8A///Z/v/d4AAAAAA=
        """

    private let gdcmSigned = """
        AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
        AAAAAAAAAAAAAAAAAAAABESUNNAgAAAFVMBAC6AAAAAgABAE9CAAACAAAAAAECAAIAVUkaADEuMi44NDAuMTAwMDguNS4xLjQuMS4xLjIAAgADAFVJBgAyLjI1LjECABAAVUkWADEuMi44NDAuMTAw
        MDguMS4yLjQuNzACABIAVUkyADEuMi44MjYuMC4xLjM2ODAwNDMuMi4xMTQzLjEwNy4xMDQuMTAzLjExNS4zLjAuMjIAAgATAFNIDABHRENNIDMuMC4yMiACABYAQUUIAGdkY21jb252CAAWAFVJGg
        AxLjIuODQwLjEwMDA4LjUuMS40LjEuMS4yAAgAGABVSQYAMi4yNS4xCABgAENTAgBDVBAAEABQTggARkFOVE9NQSAQACAATE8CAFggGABQAERTBAA0LjAgIAANAFVJBgAyLjI1LjMgAA4AVUkGADIu
        MjUuNCAAEwBJUwIAMSAgADIARFMOADMuMFwtMjAuMFw0MC4wIAA3AERTGAAwLjBcMS4wXDAuMFwwLjBcMC4wXC0xLjAoAAIAVVMCAAEAKAAEAENTDABNT05PQ0hST01FMiAoABAAVVMCAA4AKAARAF
        VTAgALACgAMABEUwgAMi4wXDIuMCAoAAABVVMCABAAKAABAVVTAgAQACgAAgFVUwIADwAoAAMBVVMCAAEAKABSEERTBAAtMjQgKABTEERTAgAyIOB/EABPQgAA//////7/AOAAAAAA/v8A4NQAAAD/
        2P/DAAsQAA4ACwEBEQD/xAAZAAEBAAMBAAAAAAAAAAAAAAAHBgMEBQ//2gAIAQEAAQAA99RMu/2aOtt0FLVV+ly7/Zo623QUtVX6XLv9mjrbdBS1Vfpcu/2aOtt0FLVV+ly7/Zo623QUtVX6XLv9mj
        rbdBS1Vfpcu/2aOtt0FLVV+ly7/Zo623QUtVX6XLv9mjrbdBS1Vfpcu/2aOtt0FLVV+ly7/Zo623QUtVX6XLv9mjrbdBS1Vfpcu/2aOtt0FLVV+ly7/Zo623QUtVX/AP/ZAP7/3eAAAAAA
        """
}
