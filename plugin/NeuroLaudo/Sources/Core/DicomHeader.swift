//  NeuroLaudo — lê, do começo de um arquivo DICOM, os poucos campos do cabeçalho que o laudo e os
//  protocolos usam e que o IsiX não informa aos complementos (campo magnético, contraste, TI, filtro, orientação).
//
//  Só o cabeçalho: nada de pixels e nada de dados do paciente. Um arquivo estranho ou cortado nunca derruba o
//  programa: devolve o que deu para ler, ou `nil` se não for DICOM.

import Foundation

enum ImagePlane: String, CaseIterable, Sendable {
    case axial, coronal, sagittal

    var label: String {
        switch self {
        case .axial: return "axial"
        case .coronal: return "coronal"
        case .sagittal: return "sagital"
        }
    }

    /// O plano mais próximo da orientação de uma imagem, pelas direções das linhas e das colunas dela.
    static func of(row: Vec3, column: Vec3) -> ImagePlane? {
        let normal = row.cross(column)
        let x = abs(normal.x), y = abs(normal.y), z = abs(normal.z)
        guard max(x, y, z) > 0.5 else { return nil }
        return z >= x && z >= y ? .axial : (y >= x ? .coronal : .sagittal)
    }
}

struct DicomHeader: Equatable, Sendable {
    var imageType: [String] = []
    var manufacturer: String?
    var contrastAgent: String?
    var bodyPart: String?
    /// O referencial das coordenadas: muda se o paciente é reposicionado no meio do exame.
    var frameOfReference: String?
    var sliceThicknessMM: Double?
    var repetitionTimeMS: Double?
    var echoTimeMS: Double?
    /// Eco-planar (0018,0020 com EP): difusão, perfusão, funcional.
    var isEchoPlanar = false
    var inversionTimeMS: Double?
    var magneticFieldT: Double?
    /// O filtro de reconstrução da tomografia; se houver dois, o primeiro.
    var kernel: String?
    /// Os seis cossenos da orientação da imagem, ou vazio.
    var orientation: [Double] = []
    /// O centro do primeiro pixel, em mm, nas coordenadas do paciente.
    var position: Vec3?
    var rows = 0
    var columns = 0
    /// A distância entre as linhas e a distância entre as colunas, em mm.
    var rowSpacingMM: Double?
    var columnSpacingMM: Double?

    init() {}

    /// O plano mais próximo da orientação da imagem.
    var plane: ImagePlane? {
        guard orientation.count == 6 else { return nil }
        return ImagePlane.of(row: Vec3(x: orientation[0], y: orientation[1], z: orientation[2]),
                             column: Vec3(x: orientation[3], y: orientation[4], z: orientation[5]))
    }

    /// Em que altura do corpo está a imagem, em mm (para cima é a cabeça): o centro e a faixa que ela ocupa.
    var heights: (center: Double, range: ClosedRange<Double>)? {
        guard let position, orientation.count == 6, rows > 0, columns > 0, let rowSpacingMM, let columnSpacingMM else { return nil }
        let across = orientation[2] * columnSpacingMM * Double(columns - 1), down = orientation[5] * rowSpacingMM * Double(rows - 1)
        let center = position.z + (across + down) / 2, half = (abs(across) + abs(down)) / 2
        return center.isFinite && half.isFinite ? (center, (center - half)...(center + half)) : nil
    }
}

// MARK: - Leitura

extension DicomHeader {
    /// Quanto do começo do arquivo basta ler: os campos procurados vêm antes da imagem.
    static let bytesNeeded = 262_144

    /// Lê o cabeçalho do começo de um arquivo DICOM (a partir do byte zero). `nil` se não for DICOM ou se a ordem
    /// dos bytes não for a comum.
    init?(bytes: [UInt8]) {
        guard bytes.count > 140, Array(bytes[128..<132]) == Array("DICM".utf8) else { return nil }
        var reader = Reader(bytes: bytes, position: 132, implicit: false)
        var syntax = ""
        // O grupo 0002 (do arquivo) é sempre explícito e diz como o resto está escrito.
        while let next = reader.peekGroup(), next == 0x0002 {
            guard let element = reader.next() else { return nil }
            if element.tag == 0x0002_0010 { syntax = reader.text(element) }
        }
        let bigEndian = "1.2.840.10008.1.2.2", deflated = "1.2.840.10008.1.2.1.99"
        guard !syntax.isEmpty, syntax != bigEndian, syntax != deflated else { return nil }
        reader.implicit = syntax == "1.2.840.10008.1.2"
        self.init()
        // Os campos vêm em ordem crescente: depois do tamanho do pixel não há mais o que procurar.
        while let element = reader.next(), element.tag <= 0x0028_0030 {
            switch element.tag {
            case 0x0028_0010: rows = reader.u16(element.value.lowerBound) ?? 0
            case 0x0028_0011: columns = reader.u16(element.value.lowerBound) ?? 0
            // Os campos particulares dos fabricantes, às vezes enormes, só atrasariam.
            case let tag where tag >> 16 & 1 == 0: store(reader.text(element), tag: tag)
            default: break
            }
        }
    }

    private mutating func store(_ text: String, tag: UInt32) {
        let parts = text.split(separator: "\\", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) }
        let first = parts.first.flatMap { $0.isEmpty ? nil : $0 }
        let number = first.flatMap(Double.init).flatMap { $0.isFinite ? $0 : nil }
        switch tag {
        case 0x0008_0008: imageType = parts.filter { !$0.isEmpty }
        case 0x0008_0070: manufacturer = first
        case 0x0018_0010: contrastAgent = first
        case 0x0018_0015: bodyPart = first
        case 0x0018_0020: isEchoPlanar = parts.contains("EP")
        case 0x0018_0050: sliceThicknessMM = number
        case 0x0018_0080: repetitionTimeMS = number
        case 0x0018_0081: echoTimeMS = number
        case 0x0018_0082: inversionTimeMS = number
        case 0x0018_0087: magneticFieldT = number
        case 0x0018_1210: kernel = first
        case 0x0020_0032:
            let values = parts.compactMap(Double.init).filter(\.isFinite)
            position = values.count == 3 ? Vec3(x: values[0], y: values[1], z: values[2]) : nil
        case 0x0020_0037:
            let values = parts.compactMap(Double.init).filter(\.isFinite)
            orientation = values.count == 6 ? values : []
        case 0x0020_0052: frameOfReference = first
        case 0x0028_0030:
            let values = parts.compactMap(Double.init).filter { $0.isFinite && $0 > 0 }
            if values.count == 2 { (rowSpacingMM, columnSpacingMM) = (values[0], values[1]) }
        default: break
        }
    }

    /// Percorre os campos do primeiro nível, pulando o conteúdo das sequências.
    private struct Reader {
        struct Element {
            var tag: UInt32
            var value: Range<Int>
        }

        let bytes: [UInt8]
        var position: Int
        var implicit: Bool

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

        func peekGroup() -> Int? { u16(position) }

        func text(_ element: Element) -> String {
            let raw = bytes[element.value]
            return String(decoding: raw, as: UTF8.self).trimmingCharacters(in: CharacterSet(charactersIn: " \0"))
        }

        /// O próximo campo, com o tamanho já conferido; `nil` no fim do que foi lido do arquivo.
        mutating func next() -> Element? {
            guard let (tag, length, start) = header(at: position) else { return nil }
            if length == Self.undefined {
                guard let end = skipSequence(from: start, depth: 0) else { return nil }
                position = end
                return Element(tag: tag, value: start..<start)
            }
            guard start + length <= bytes.count else { return nil }
            position = start + length
            return Element(tag: tag, value: start..<(start + length))
        }

        private func header(at: Int) -> (tag: UInt32, length: Int, start: Int)? {
            guard let group = u16(at), let element = u16(at + 2) else { return nil }
            let tag = UInt32(group) << 16 | UInt32(element)
            // Itens e delimitadores nunca têm tipo escrito.
            if implicit || group == 0xfffe {
                guard let length = u32(at + 4) else { return nil }
                return (tag, length, at + 8)
            }
            guard at + 8 <= bytes.count else { return nil }
            let vr = String(decoding: bytes[(at + 4)..<(at + 6)], as: UTF8.self)
            if Self.longForms.contains(vr) {
                guard let length = u32(at + 8) else { return nil }
                return (tag, length, at + 12)
            }
            guard let length = u16(at + 6) else { return nil }
            return (tag, length, at + 8)
        }

        /// O fim de uma sequência de tamanho indefinido que começa em `from`, passando por cima do que há dentro.
        private func skipSequence(from: Int, depth: Int) -> Int? {
            guard depth < 16 else { return nil }
            var at = from
            while let (tag, length, start) = header(at: at) {
                if tag == 0xfffe_e0dd { return start }
                if tag == 0xfffe_e00d {
                    at = start
                } else if length == Self.undefined {
                    // Um item segue campo a campo; uma sequência de dentro é pulada inteira.
                    if tag == 0xfffe_e000 {
                        at = start
                    } else {
                        guard let end = skipSequence(from: start, depth: depth + 1) else { return nil }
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
}
