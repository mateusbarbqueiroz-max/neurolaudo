//  NeuroLaudo — JPEG sem perda (ITU-T T.81, processo 14), o que os PACS mais usam para guardar e mandar tomografias e ressonâncias: cada
//  ponto é a diferença para uma previsão feita com os vizinhos já lidos, em código de Huffman.

import Foundation

/// Um quadro já descomprimido, com os pontos como foram entregues a quem o comprimiu.
struct DecodedFrame: Equatable, Sendable {
    var rows: Int
    var columns: Int
    /// Quantos bits tem cada ponto.
    var bits: Int
    var isSigned = false
    /// Linha a linha.
    var values: [Int32]

    /// Mais pontos que isto (8192 x 8192) não são um corte, e sim um arquivo estragado.
    static let mostPoints = 1 << 26
}

enum LosslessJPEG {
    /// `nil` se não é JPEG sem perda de um componente só, ou se os dados não acabam junto com o último ponto.
    static func decode(_ bytes: UnsafeBufferPointer<UInt8>) -> DecodedFrame? {
        func u16(_ at: Int) -> Int { Int(bytes[at]) << 8 | Int(bytes[at + 1]) }
        guard bytes.count > 4, u16(0) == 0xffd8 else { return nil }
        // Onde está a tabela de cada número, e de quantos em quantos pontos a previsão recomeça.
        var at = 2, frame: DecodedFrame?, tables = [Range<Int>?](repeating: nil, count: 4), interval = 0
        while at + 4 <= bytes.count, bytes[at] == 0xff {
            let marker = bytes[at + 1], start = at + 4, end = at + 2 + u16(at + 2)
            if marker == 0xff { at += 1; continue }
            guard end >= start, end <= bytes.count else { return nil }
            switch marker {
            case 0xc3:
                guard end - start >= 9, bytes[start + 5] == 1 else { return nil }
                frame = DecodedFrame(rows: u16(start + 1), columns: u16(start + 3), bits: Int(bytes[start]), values: [])
            case 0xc4:
                var next = start
                while next + 17 <= end {
                    let symbols = (1...16).reduce(0) { $0 + Int(bytes[next + $1]) }, name = Int(bytes[next])
                    guard next + 17 + symbols <= end else { return nil }
                    if name < 4 { tables[name] = (next + 1)..<(next + 17 + symbols) }
                    next += 17 + symbols
                }
            case 0xdd:
                guard end - start >= 2 else { return nil }
                interval = u16(start)
            case 0xda:
                guard var frame, end - start >= 6, bytes[start] == 1, bytes[start + 2] >> 4 < 4, let place = tables[Int(bytes[start + 2] >> 4)],
                      let codes = table(bytes[place]) else { return nil }
                let shift = Int(bytes[start + 5] & 15), count = frame.rows * frame.columns
                // Cada ponto gasta pelo menos um bit.
                guard (2...16).contains(frame.bits), shift < frame.bits, count > 0, count <= DecodedFrame.mostPoints, (bytes.count - end) * 8 >= count,
                      (1...7).contains(bytes[start + 3]), interval % frame.columns == 0 else { return nil }
                frame.values = [Int32](repeating: 0, count: count)
                guard read(JPEGBits(bytes, from: end), codes, predictor: Int(bytes[start + 3]), shift: Int32(shift), restart: interval / frame.columns,
                           into: &frame) else { return nil }
                return frame
            // Outro processo: com perda, progressivo, aritmético.
            case 0xc0...0xcf, 0xd8, 0xd9: return nil
            default: break
            }
            at = end
        }
        return nil
    }

    /// Para cada começo possível de 16 bits, o comprimento do código dele (em cima) e quantos bits de diferença vêm depois. Zero: não existe.
    private static func table(_ raw: Slice<UnsafeBufferPointer<UInt8>>) -> [UInt16]? {
        var table = [UInt16](repeating: 0, count: 1 << 16), code = 0, next = raw.startIndex + 16
        for length in 1...16 {
            for _ in 0..<raw[raw.startIndex + length - 1] {
                let end = code + 1 << (16 - length), bits = raw[next]
                guard end <= table.count, bits <= 16 else { return nil }
                for index in code..<end { table[index] = UInt16(length) << 8 | UInt16(bits) }
                (code, next) = (end, next + 1)
            }
        }
        return table
    }

    /// Os pontos de `frame`, com a previsão recomeçando a cada `restart` linhas (zero: nunca).
    private static func read(_ data: JPEGBits, _ codes: [UInt16], predictor: Int, shift: Int32, restart: Int, into frame: inout DecodedFrame) -> Bool {
        let (rows, columns) = (frame.rows, frame.columns), middle = Int32(1) << (Int32(frame.bits) - shift - 1)
        var bits = data, all: Int32 = 0
        let isWhole = frame.values.withUnsafeMutableBufferPointer { points in
            codes.withUnsafeBufferPointer { codes in
                for row in 0..<rows {
                    let line = row * columns, isFirst = row == 0 || (restart > 0 && row % restart == 0)
                    if isFirst, row > 0, !bits.passRestart((row / restart - 1) % 8) { return false }
                    var left = ((isFirst ? middle : points[line - columns]) &+ bits.difference(codes)) & 0xffff
                    points[line] = left
                    all |= left
                    if isFirst || predictor == 1 {
                        for column in 1..<columns {
                            left = (left &+ bits.difference(codes)) & 0xffff
                            points[line + column] = left
                            all |= left
                        }
                    } else {
                        var corner = points[line - columns]
                        for column in 1..<columns {
                            let above = points[line - columns + column], guess: Int32
                            switch predictor {
                            case 2: guess = above
                            case 3: guess = corner
                            case 4: guess = left + above - corner
                            case 5: guess = left + ((above - corner) >> 1)
                            case 6: guess = above + ((left - corner) >> 1)
                            default: guess = (left + above) >> 1
                            }
                            left = (guess &+ bits.difference(codes)) & 0xffff
                            points[line + column] = left
                            all |= left
                            corner = above
                        }
                    }
                    if bits.isOver { return false }
                }
                if shift > 0 { for index in points.indices { points[index] <<= shift } }
                return bits.isAtEnd()
            }
        }
        // Um ponto que não cabe nos bits declarados: dados estragados.
        return isWhole && all >> (Int32(frame.bits) - shift) == 0
    }
}

/// Os bits de um trecho de dados de um JPEG, sem o zero que segue cada 0xff. Depois do primeiro marcador, ou do fim, vêm zeros.
struct JPEGBits {
    private let bytes: UnsafeBufferPointer<UInt8>
    private var at: Int
    /// Os próximos `count` bits, encostados em cima; os últimos `missing` deles não existem nos dados.
    private var store: UInt64 = 0
    private var count = 0
    private var missing = 0

    init(_ bytes: UnsafeBufferPointer<UInt8>, from at: Int) { (self.bytes, self.at) = (bytes, at) }

    /// Se já se leu mais do que havia.
    var isOver: Bool { missing > count }

    /// Se os dados acabam aqui: falta no máximo o que completa o último byte.
    mutating func isAtEnd() -> Bool {
        fill()
        return missing > 0 && !isOver && count - missing < 8
    }

    /// Passa pelo marcador de reinício de número `number`; falso se não é ele que vem agora.
    mutating func passRestart(_ number: Int) -> Bool {
        guard isAtEnd() else { return false }
        while at + 1 < bytes.count, bytes[at] == 0xff, bytes[at + 1] == 0xff { at += 1 }
        guard at + 1 < bytes.count, bytes[at + 1] == 0xd0 + UInt8(number) else { return false }
        self = JPEGBits(bytes, from: at + 2)
        return true
    }

    @inline(__always) private mutating func fill() {
        while count <= 56 {
            var byte: UInt8 = 0
            if at < bytes.count, bytes[at] != 0xff {
                byte = bytes[at]
                at += 1
            } else if at + 1 < bytes.count, bytes[at + 1] == 0 {
                byte = 0xff
                at += 2
            } else {
                missing += 8
            }
            store |= UInt64(byte) << UInt64(56 - count)
            count += 8
        }
    }

    @inline(__always) private mutating func drop(_ length: Int) {
        store <<= UInt64(length)
        count -= length
    }

    /// A próxima diferença.
    @inline(__always) mutating func difference(_ codes: UnsafeBufferPointer<UInt16>) -> Int32 {
        if count < 32 { fill() }
        let code = Int(codes[Int(store >> 48)]), size = code & 0xff
        // Um código que não existe: como se os dados tivessem acabado.
        if code == 0 { missing = .max / 2 }
        drop(code >> 8)
        guard size > 0 else { return 0 }
        guard size < 16 else { return 32768 }
        let value = Int32(truncatingIfNeeded: store >> UInt64(64 - size))
        drop(size)
        return value >> Int32(size - 1) == 0 ? value - (1 << Int32(size)) + 1 : value
    }
}
