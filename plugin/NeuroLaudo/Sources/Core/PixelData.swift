//  NeuroLaudo — os pontos da imagem de um arquivo DICOM, comprimidos ou não. Só tons de cinza, de 8 ou 16 bits. O que não se sabe ler, ou
//  chega incompleto, não vira imagem.

import Foundation

struct PixelData {
    private var samples = 1
    /// Quantos bits cada ponto ocupa, quantos deles valem, e a posição do mais alto que vale.
    private var allocated = 0
    private var stored: Int?
    private var high: Int?
    private var isSigned = false
    private var isGrey = true
    private var isCT = false
    private var element: DicomReader.Element?

    /// Se já se chegou à imagem: ela é o último campo que interessa.
    var isFound: Bool { element != nil }

    /// Guarda um campo, se é sobre os pontos.
    mutating func store(_ element: DicomReader.Element, from reader: DicomReader) {
        switch element.tag {
        case 0x0008_0060: isCT = reader.text(element).hasPrefix("CT")
        case 0x0028_0002: samples = reader.u16(element.value.lowerBound) ?? 0
        case 0x0028_0004: isGrey = reader.text(element).hasPrefix("MONOCHROME")
        case 0x0028_0100: allocated = reader.u16(element.value.lowerBound) ?? 0
        case 0x0028_0101: stored = reader.u16(element.value.lowerBound)
        case 0x0028_0102: high = reader.u16(element.value.lowerBound)
        case 0x0028_0103: isSigned = reader.u16(element.value.lowerBound) == 1
        case DicomReader.pixels: self.element = element
        default: break
        }
    }

    /// Os pontos, linha a linha, cada um multiplicado por `scale` e somado a `base`. `jpeg2000`: quem lê esse formato.
    func points(rows: Int, columns: Int, scale: Float, base: Float, in reader: DicomReader, jpeg2000: JPEG2000.Reader? = nil) -> [Float]? {
        let count = rows * columns
        guard let element, samples == 1, isGrey, allocated == 16 || allocated == 8, count > 0, count <= DecodedFrame.mostPoints else { return nil }
        // Os bits que não valem podem trazer qualquer coisa. Se os números do cabeçalho não combinam entre si, valem todos.
        let used = stored.flatMap { (1...allocated).contains($0) && (high ?? $0 - 1) == $0 - 1 ? $0 : nil } ?? allocated
        switch reader.syntax {
        case "1.2.840.10008.1.2", "1.2.840.10008.1.2.1":
            guard element.value.count >= count * allocated / 8 else { return nil }
            return reader.bytes[element.value].withUnsafeBufferPointer { raw in
                allocated == 8 ? points(count, used, scale, base) { Int32(raw[$0]) }
                    : points(count, used, scale, base) { Int32(raw[2 * $0]) | Int32(raw[2 * $0 + 1]) << 8 }
            }
        default:
            guard let pieces = reader.fragments(of: element)?.dropFirst(), !pieces.isEmpty,
                  let frame = frame(pieces.count == 1 ? reader.bytes[pieces[1]] : pieces.reduce(into: []) { $0 += reader.bytes[$1] }, reader.syntax, jpeg2000),
                  (frame.rows, frame.columns) == (rows, columns), frame.bits <= allocated else { return nil }
            // Na TC, 256 tons em 16 bits são degraus de 256 HU: sobra o osso, e colunas de pacientes diferentes podem parecer a mesma (3 em
            // 272 pares de exames públicos; com a imagem inteira, 1). Até 128 HU, e na RM com qualquer número de tons, não muda nada.
            if isCT, JPEG2000.syntaxes.contains(reader.syntax), Float(1 << max(frame.bits - 8, 0)) * abs(scale) > 128 { return nil }
            // Menos bits do que o cabeçalho diz: só dá para saber o que são se nenhum chega ao que seria o sinal.
            if frame.bits < used, frame.isSigned != isSigned, frame.values.contains(where: { $0 < 0 || $0 >> Int32(frame.bits - 1) != 0 }) { return nil }
            return frame.values.withUnsafeBufferPointer { values in points(count, min(used, frame.bits), scale, base) { values[$0] } }
        }
    }

    /// Uma imagem comprimida, se o formato é um dos que se sabe ler.
    private func frame(_ data: ArraySlice<UInt8>, _ syntax: String, _ jpeg2000: JPEG2000.Reader?) -> DecodedFrame? {
        switch syntax {
        case "1.2.840.10008.1.2.4.57", "1.2.840.10008.1.2.4.70": return data.withUnsafeBufferPointer(LosslessJPEG.decode)
        case _ where JPEG2000.syntaxes.contains(syntax): return jpeg2000.flatMap { JPEG2000.decode([UInt8](data), with: $0) }
        default: return nil
        }
    }

    /// Só os `used` bits de baixo de cada valor, com ou sem sinal.
    @inline(__always) private func points(_ count: Int, _ used: Int, _ scale: Float, _ base: Float, _ value: (Int) -> Int32) -> [Float] {
        let unused = 32 - used
        guard isSigned else { return (0..<count).map { Float((UInt32(bitPattern: value($0)) << unused) >> unused) * scale + base } }
        return (0..<count).map { Float((value($0) << unused) >> unused) * scale + base }
    }
}
