//  NeuroLaudo — um corte lido direto do arquivo, sem abrir a série: os pontos da imagem e o lugar dela no paciente.

import Foundation

struct PlacedSlice: Sendable {
    var header: DicomHeader
    /// Linha a linha, na escala do aparelho (UH na tomografia).
    var pixels: [Float]

    init(header: DicomHeader, pixels: [Float]) {
        self.header = header
        self.pixels = pixels
    }

    /// Lê o arquivo inteiro. `nil` se os pontos estão comprimidos, se não é uma imagem em tons de cinza ou se não se sabe onde ela está.
    init?(file bytes: [UInt8]) {
        guard var reader = DicomReader(file: bytes) else { return nil }
        var header = DicomHeader(), samples = 1, bits = 0, isSigned = false, slope = 1.0, intercept = 0.0, data: Range<Int>?
        while data == nil, let element = reader.next() {
            switch element.tag {
            case 0x0028_0002: samples = reader.u16(element.value.lowerBound) ?? 0
            case 0x0028_0100: bits = reader.u16(element.value.lowerBound) ?? 0
            case 0x0028_0103: isSigned = reader.u16(element.value.lowerBound) == 1
            case 0x0028_1052: intercept = Double(reader.text(element)) ?? 0
            case 0x0028_1053: slope = Double(reader.text(element)) ?? 1
            case 0x7fe0_0010: data = element.value
            default: header.store(element, from: reader)
            }
        }
        let count = header.rows * header.columns
        guard let data, samples == 1, bits == 16 || bits == 8, count > 0, data.count >= count * bits / 8, header.position != nil,
              header.orientation.count == 6, header.rowSpacingMM != nil, header.columnSpacingMM != nil else { return nil }
        let (scale, base) = (Float(slope), Float(intercept))
        self.init(header: header, pixels: bytes[data].withUnsafeBufferPointer { raw in
            (0..<count).map { index in
                guard bits == 16 else { return Float(raw[index]) * scale + base }
                let word = UInt16(raw[2 * index]) | UInt16(raw[2 * index + 1]) << 8
                return (isSigned ? Float(Int16(bitPattern: word)) : Float(word)) * scale + base
            }
        })
    }
}
