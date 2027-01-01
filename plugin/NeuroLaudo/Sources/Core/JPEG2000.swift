//  NeuroLaudo — imagens em JPEG 2000. Quem as lê é o macOS (Glue/SystemImages.swift), que devolve só 256 tons. O começo dos dados diz de
//  quantos bits eram os pontos e se tinham sinal, e com isso cada tom volta à escala do aparelho. Para sobrepor dois sagitais de RM basta
//  (medido em exames reais, docs/ANALISE-PLANTAO.md); para medir um ponto, não.

import Foundation

enum JPEG2000 {
    /// A imagem em 256 tons, linha a linha: os 8 bits de cima de cada ponto, arredondados.
    struct Shades: Equatable, Sendable {
        var rows: Int
        var columns: Int
        var values: [UInt8]
    }

    /// Lê os bytes da imagem. `nil`: não conseguiu.
    typealias Reader = @Sendable ([UInt8]) -> Shades?

    /// Sem perda e com perda.
    static let syntaxes: Set<String> = ["1.2.840.10008.1.2.4.90", "1.2.840.10008.1.2.4.91"]

    static func decode(_ data: [UInt8], with read: Reader) -> DecodedFrame? {
        // A imagem começa com duas marcas seguidas; alguns programas põem antes o cabeçalho de um arquivo JP2.
        let marks: [UInt8] = [0xff, 0x4f, 0xff, 0x51], size = 43
        guard let start = (0..<max(min(data.count - size, 4096) + 1, 0)).first(where: { data[$0..<$0 + 4].elementsEqual(marks) }) else { return nil }
        let depth = Int(data[start + 42] & 0x7f) + 1, isSigned = data[start + 42] & 0x80 != 0
        guard data[start + 40] == 0, data[start + 41] == 1, (8...16).contains(depth), let shades = read(data) else { return nil }
        guard shades.rows > 0, shades.columns > 0, shades.values.count == shades.rows * shades.columns else { return nil }
        let lost = Int32(depth - 8), lowest: Int32 = isSigned ? 1 << Int32(depth - 1) : 0
        return DecodedFrame(rows: shades.rows, columns: shades.columns, bits: depth, isSigned: isSigned,
                            values: shades.values.map { (Int32($0) << lost) - lowest })
    }
}
