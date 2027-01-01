//  NeuroLaudo — percorre os campos de um arquivo DICOM. Um arquivo estranho ou cortado nunca derruba o programa.

import Foundation

/// Percorre os campos do primeiro nível, pulando o conteúdo das sequências.
struct DicomReader {
    struct Element {
        var tag: UInt32
        /// Vazio nas sequências e nas imagens comprimidas que não dizem o próprio tamanho.
        var value: Range<Int>
        /// O mesmo, com o conteúdo delas também.
        var content: Range<Int>
    }

    let bytes: [UInt8]
    private(set) var position = 132
    private(set) var implicit = false
    /// Como o arquivo está escrito (0002,0010).
    private(set) var syntax = ""

    /// Pronto para ler o primeiro campo depois dos do próprio arquivo. `nil` se não for DICOM ou se a ordem dos bytes não for a comum.
    init?(file bytes: [UInt8]) {
        guard bytes.count > 140, Array(bytes[128..<132]) == Array("DICM".utf8) else { return nil }
        self.bytes = bytes
        // O grupo 0002 (do arquivo) é sempre explícito e diz como o resto está escrito.
        while u16(position) == 0x0002 {
            guard let element = next() else { return nil }
            if element.tag == 0x0002_0010 { syntax = text(element) }
        }
        let bigEndian = "1.2.840.10008.1.2.2", deflated = "1.2.840.10008.1.2.1.99"
        guard !syntax.isEmpty, syntax != bigEndian, syntax != deflated else { return nil }
        implicit = syntax == "1.2.840.10008.1.2"
    }

    private static let undefined = 0xffff_ffff
    private static let longForms: Set<String> = ["OB", "OD", "OF", "OL", "OV", "OW", "SQ", "SV", "UC", "UN", "UR", "UT", "UV"]

    func u16(_ at: Int) -> Int? {
        guard at >= 0, at + 2 <= bytes.count else { return nil }
        return Int(bytes[at]) | Int(bytes[at + 1]) << 8
    }

    func u32(_ at: Int) -> Int? {
        guard let low = u16(at), let high = u16(at + 2) else { return nil }
        return low | high << 16
    }

    /// Os aparelhos mais antigos gravam os acentos em Latin-1, que não é UTF-8 válido.
    func text(_ element: Element) -> String {
        let raw = bytes[element.value]
        let text = String(bytes: raw, encoding: .utf8) ?? String(bytes: raw, encoding: .isoLatin1) ?? ""
        return text.trimmingCharacters(in: CharacterSet(charactersIn: " \0"))
    }

    /// O próximo campo, com o tamanho já conferido; `nil` no fim do que foi lido do arquivo.
    mutating func next() -> Element? {
        guard let (tag, length, start, isUnknown) = header(at: position) else { return nil }
        if length == Self.undefined {
            // Uma imagem comprimida sem a marca do fim vai até o fim do arquivo: quem a lê confere se está inteira.
            guard let end = skipSequence(from: start, depth: 0, isUnknown) ?? (tag == Self.pixels ? bytes.count : nil) else { return nil }
            position = end
            return Element(tag: tag, value: start..<start, content: start..<end)
        }
        guard start + length <= bytes.count else { return nil }
        position = start + length
        return Element(tag: tag, value: start..<(start + length), content: start..<(start + length))
    }

    /// O campo dos pontos da imagem.
    static let pixels: UInt32 = 0x7fe0_0010

    /// Os pedaços de uma imagem comprimida; o primeiro é a tabela de onde começa cada quadro. `nil` se algum está cortado.
    func fragments(of element: Element) -> [Range<Int>]? {
        var at = element.content.lowerBound, pieces: [Range<Int>] = []
        while let (tag, length, start, _) = header(at: at), tag == 0xfffe_e000 {
            guard start + length <= bytes.count else { return nil }
            pieces.append(start..<(start + length))
            at = start + length
        }
        return pieces
    }

    /// `isUnknown`: o tipo do campo está escrito como desconhecido (UN).
    private func header(at: Int) -> (tag: UInt32, length: Int, start: Int, isUnknown: Bool)? {
        guard let group = u16(at), let element = u16(at + 2) else { return nil }
        let tag = UInt32(group) << 16 | UInt32(element)
        // Itens e delimitadores nunca têm tipo escrito.
        if implicit || group == 0xfffe {
            guard let length = u32(at + 4) else { return nil }
            return (tag, length, at + 8, false)
        }
        guard at + 8 <= bytes.count else { return nil }
        let vr = String(decoding: bytes[(at + 4)..<(at + 6)], as: UTF8.self)
        if Self.longForms.contains(vr) {
            guard let length = u32(at + 8) else { return nil }
            return (tag, length, at + 12, vr == "UN")
        }
        guard let length = u16(at + 6) else { return nil }
        return (tag, length, at + 8, false)
    }

    /// O fim de uma sequência de tamanho indefinido que começa em `from`, passando por cima do que há dentro.
    private func skipSequence(from: Int, depth: Int, _ isUnknown: Bool) -> Int? {
        guard depth < 16 else { return nil }
        // Dentro de uma sequência de tipo desconhecido, nenhum campo tem o tipo escrito.
        if isUnknown, !implicit {
            var inner = self
            inner.implicit = true
            return inner.skipSequence(from: from, depth: depth, false)
        }
        var at = from
        while let (tag, length, start, isUnknown) = header(at: at) {
            if tag == 0xfffe_e0dd { return start }
            if tag == 0xfffe_e00d {
                at = start
            } else if length == Self.undefined {
                // Um item segue campo a campo; uma sequência de dentro é pulada inteira.
                if tag == 0xfffe_e000 {
                    at = start
                } else {
                    guard let end = skipSequence(from: start, depth: depth + 1, isUnknown) else { return nil }
                    at = end
                }
            } else {
                guard start + length <= bytes.count else { return nil }
                at = start + length
            }
        }
        return nil
    }
}
