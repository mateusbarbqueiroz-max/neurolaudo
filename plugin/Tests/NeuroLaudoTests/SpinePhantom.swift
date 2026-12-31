import Foundation
@testable import NeuroLaudo

/// Uma coluna de mentira para os testes: discos, canal, forames e processos espinhosos, com distâncias desiguais como as de verdade.
struct SpinePhantom {
    /// A altura do meio de cada disco, em mm, de baixo para cima.
    var discs: [Double] = [-118, -84, -47, -12, 21, 52, 82, 110]
    /// A curva da coluna: até quantos mm para trás, em quantos mm de altura e a partir de onde.
    var curve = (depth: 18.0, length: 55.0, start: 20.0)
    /// Quanto a mesa e a posição do paciente deslocaram o corpo.
    var table = Vec3(x: 0, y: 0, z: 0)
    var gain: Float = 1
    var noise: Float = 0

    /// Vértebras todas iguais, sem nada que diga qual é qual: nenhuma posição se destaca.
    static func regular(_ first: Double) -> SpinePhantom { SpinePhantom(discs: (0..<30).map { first + Double($0) * 22 }) }

    /// O sinal em um ponto do paciente.
    func value(_ point: Vec3) -> Float {
        let p = point - table
        guard abs(p.x) < 150, p.y > -100, p.y < 85 else { return 0 }
        let isRegular = discs.count > 12, y = p.y - (isRegular ? 0 : curve.depth * sin((p.z + curve.start) / curve.length))
        let near = discs.indices.min { abs(discs[$0] - p.z) < abs(discs[$1] - p.z) } ?? 0
        let turn = isRegular ? 0 : near, distance = abs(discs[near] - p.z)
        func signal() -> Float {
            if y > 60 { return 350 + Float(y) }
            // O processo espinhoso fica abaixo do disco, mais ou menos conforme a vértebra.
            let spinous: Double = p.z - discs[near] + 12 + 4 * Double(turn % 3)
            if y > 32 { return abs(p.x) < 5 && abs(spinous) < 7 ? 110 : 260 }
            if y > 14, y < 27, abs(p.x) < 9 { return abs(y - 20) < 4 && abs(p.x) < 5 && (isRegular || p.z > 30) ? 160 : 300 }
            if y > 12, y < 24, abs(p.x) < 18 { return distance < 10 ? 230 : 120 }
            if y > -22, y < 12, abs(p.x) < 22 {
                if distance < 4.5 { return 90 + 37 * Float(turn % 3) }
                let body: Float = 130 + 8 * Float(turn % 4)
                return distance < 6 ? 40 : body
            }
            if y > -50, y < -35, abs(p.x - 10) < 9, isRegular || p.z > -60 { return 20 }
            return 110
        }
        return signal() * gain
    }

    /// Cortes sagitais nas posições laterais `sides`; `center`: o meio do campo, para trás e para cima.
    func sagittal(sides: [Double], center: (back: Double, up: Double), size: Int = 120, spacing: Double = 1.7) -> [PlacedSlice] {
        var seed: UInt64 = 11
        func grain() -> Float {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return (Float(seed >> 40) / Float(1 << 24) - 0.5) * noise
        }
        return sides.map { x in
            var header = DicomHeader()
            header.orientation = [0, 1, 0, 0, 0, -1]
            (header.rows, header.columns, header.rowSpacingMM, header.columnSpacingMM) = (size, size, spacing, spacing)
            let half = Double(size - 1) / 2 * spacing, corner = Vec3(x: x, y: center.back - half, z: center.up + half)
            header.position = corner
            var pixels: [Float] = []
            pixels.reserveCapacity(size * size)
            for row in 0..<size {
                for column in 0..<size {
                    let point = Vec3(x: x, y: corner.y + Double(column) * spacing, z: corner.z - Double(row) * spacing)
                    pixels.append(value(point) + grain())
                }
            }
            return PlacedSlice(header: header, pixels: pixels)
        }
    }
}

extension PlacedSlice {
    /// O mesmo corte como arquivo DICOM.
    func file(syntax: String = "1.2.840.10008.1.2.1") -> [UInt8] {
        func text(_ values: [Double]) -> String { values.map { String(format: "%.4f", $0) }.joined(separator: "\\") }
        var file = DicomBytes(transferSyntax: syntax)
        file.add(0x0018, 0x0050, "DS", "4")
        if let position = header.position { file.add(0x0020, 0x0032, "DS", text([position.x, position.y, position.z])) }
        file.add(0x0020, 0x0037, "DS", text(header.orientation))
        file.add(0x0028, 0x0002, "US", raw: DicomBytes.u16(1))
        file.add(0x0028, 0x0010, "US", raw: DicomBytes.u16(header.rows))
        file.add(0x0028, 0x0011, "US", raw: DicomBytes.u16(header.columns))
        file.add(0x0028, 0x0030, "DS", text([header.rowSpacingMM ?? 1, header.columnSpacingMM ?? 1]))
        file.add(0x0028, 0x0100, "US", raw: DicomBytes.u16(16))
        file.add(0x0028, 0x0103, "US", raw: DicomBytes.u16(1))
        file.add(0x7fe0, 0x0010, "OW", raw: pixels.flatMap { DicomBytes.u16(Int(Int16($0.rounded())) & 0xffff) })
        return file.bytes
    }
}
