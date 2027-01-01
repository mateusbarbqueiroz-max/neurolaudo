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
    /// O nome da série. O IsiX entrega no lugar dele o do protocolo do aparelho, que em muitos exames é o mesmo em todas as séries.
    var seriesDescription: String?
    var contrastAgent: String?
    /// Muitos aparelhos deixam vazio o nome do contraste e preenchem estes: o ingrediente, a via e o volume (ml) ou a dose, o maior deles.
    var contrastIngredient: String?
    var contrastRoute: String?
    var contrastDose: Double?
    var bodyPart: String?
    /// O referencial das coordenadas: muda se o paciente é reposicionado no meio do exame.
    var frameOfReference: String?
    var sliceThicknessMM: Double?
    var repetitionTimeMS: Double?
    var echoTimeMS: Double?
    /// Eco-planar (0018,0020 com EP): difusão, perfusão, funcional.
    var isEchoPlanar = false
    /// Aquisição 3D (0018,0023), ou a reformatação de uma.
    var isVolumetric = false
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

    /// Da primeira à última coluna e da primeira à última linha da imagem, em mm.
    private var sides: (across: Vec3, down: Vec3)? {
        guard orientation.count == 6, rows > 0, columns > 0, let rowSpacingMM, let columnSpacingMM else { return nil }
        return (Vec3(x: orientation[0], y: orientation[1], z: orientation[2]) * (columnSpacingMM * Double(columns - 1)),
                Vec3(x: orientation[3], y: orientation[4], z: orientation[5]) * (rowSpacingMM * Double(rows - 1)))
    }

    /// O meio da imagem.
    var center: Vec3? {
        guard let position, let sides else { return nil }
        return position + (sides.across + sides.down) * 0.5
    }

    /// Em que altura do corpo está a imagem, em mm (para cima é a cabeça): o centro e a faixa que ela ocupa.
    var heights: (center: Double, range: ClosedRange<Double>)? {
        guard let center = center?.z, let sides else { return nil }
        let half = (abs(sides.across.z) + abs(sides.down.z)) / 2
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
        guard var reader = DicomReader(file: bytes) else { return nil }
        self.init()
        // Os campos vêm em ordem crescente: depois do tamanho do pixel não há mais o que procurar.
        while let element = reader.next(), element.tag <= 0x0028_0030 { store(element, from: reader) }
    }

    /// Guarda um campo, se for um dos procurados.
    mutating func store(_ element: DicomReader.Element, from reader: DicomReader) {
        switch element.tag {
        case 0x0028_0010: rows = reader.u16(element.value.lowerBound) ?? 0
        case 0x0028_0011: columns = reader.u16(element.value.lowerBound) ?? 0
        // Os campos particulares dos fabricantes, às vezes enormes, só atrasariam.
        case let tag where tag >> 16 & 1 == 0: store(reader.text(element), tag: tag)
        default: break
        }
    }

    private mutating func store(_ text: String, tag: UInt32) {
        let parts = text.split(separator: "\\", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) }
        let first = parts.first.flatMap { $0.isEmpty ? nil : $0 }
        let number = first.flatMap(Double.init).flatMap { $0.isFinite ? $0 : nil }
        switch tag {
        case 0x0008_0008: imageType = parts.filter { !$0.isEmpty }
        case 0x0008_0070: manufacturer = first
        case 0x0008_103E: seriesDescription = text.isEmpty ? nil : text
        case 0x0018_0010: contrastAgent = first
        case 0x0018_0015: bodyPart = first
        case 0x0018_0020: isEchoPlanar = parts.contains("EP")
        case 0x0018_0023: isVolumetric = first == "3D"
        case 0x0018_0050: sliceThicknessMM = number
        case 0x0018_0080: repetitionTimeMS = number
        case 0x0018_0081: echoTimeMS = number
        case 0x0018_0082: inversionTimeMS = number
        case 0x0018_0087: magneticFieldT = number
        case 0x0018_1040: contrastRoute = first
        case 0x0018_1041, 0x0018_1044: contrastDose = [contrastDose, number].compactMap { $0 }.max()
        case 0x0018_1048: contrastIngredient = first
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
}
