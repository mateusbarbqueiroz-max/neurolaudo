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

    /// Lê o arquivo inteiro. `nil` se não é uma imagem em tons de cinza que se sabe ler ou se não se sabe onde ela está. Sem `jpeg2000`,
    /// esse formato é um dos que não se sabe ler.
    init?(file bytes: [UInt8], jpeg2000: JPEG2000.Reader? = nil) {
        guard var reader = DicomReader(file: bytes) else { return nil }
        var header = DicomHeader(), data = PixelData(), slope = 1.0, intercept = 0.0
        while !data.isFound, let element = reader.next() {
            switch element.tag {
            case 0x0028_1052: intercept = Double(reader.text(element)) ?? 0
            case 0x0028_1053: slope = Double(reader.text(element)) ?? 1
            default:
                data.store(element, from: reader)
                if element.tag <= 0x0028_0030 { header.store(element, from: reader) }
            }
        }
        guard header.position != nil, header.orientation.count == 6, header.rowSpacingMM != nil, header.columnSpacingMM != nil,
              let pixels = data.points(rows: header.rows, columns: header.columns, scale: Float(slope), base: Float(intercept), in: reader,
                                       jpeg2000: jpeg2000)
        else { return nil }
        self.init(header: header, pixels: pixels)
    }
}
