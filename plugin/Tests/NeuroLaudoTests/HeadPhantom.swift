import Foundation
import IsiXPluginKit
@testable import NeuroLaudo

/// Uma cabeça de mentira: um elipsoide com ventrículos, cerebelo e uma órbita de cada lado, de perfil diferente na frente e atrás.
struct HeadPhantom {
    /// Como a cabeça está na mesa: a rotação e o deslocamento de quem a tem reta e centrada na origem.
    var place = RigidMove.shift(Vec3(x: 0, y: 0, z: 0), to: Vec3(x: 0, y: 0, z: 0))
    /// Só em um dos exames.
    var hasLesion = false
    var gain: Float = 1
    /// Em unidades Hounsfield, com o ar em -1000 e -2048 fora do círculo do aparelho, que não anda com a cabeça.
    var isCT = false

    /// O sinal em um ponto da cabeça reta. A borda se mistura em 5 mm, como nas células da imagem.
    func value(_ p: Vec3) -> Float {
        var value: Float = 0
        /// Põe `shape` por cima do que há.
        func put(_ c: Vec3, _ r: Vec3, _ shape: Float) {
            let d = p - c, x = d.x / r.x, y = d.y / r.y, z = d.z / r.z, far = (x * x + y * y + z * z).squareRoot()
            let part = min(max((1 - far) * min(r.x, r.y, r.z) / 5 + 0.5, 0), 1)
            value += (shape - value) * Float(part)
        }
        put(Vec3(x: 0, y: 25, z: -70), Vec3(x: 45, y: 45, z: 60), 250)
        put(Vec3(x: 0, y: 0, z: 0), Vec3(x: 72, y: 92, z: 75), 250)
        put(Vec3(x: 0, y: 0, z: 0), Vec3(x: 64, y: 84, z: 67), 600)
        put(Vec3(x: 0, y: 48, z: -35), Vec3(x: 46, y: 28, z: 20), 420)
        put(Vec3(x: 14, y: -5, z: 12), Vec3(x: 7, y: 32, z: 12), 120)
        put(Vec3(x: -14, y: -5, z: 12), Vec3(x: 7, y: 26, z: 12), 120)
        put(Vec3(x: 32, y: -74, z: -30), Vec3(x: 13, y: 13, z: 13), 900)
        put(Vec3(x: -32, y: -74, z: -30), Vec3(x: 13, y: 13, z: 13), 900)
        if hasLesion { put(Vec3(x: -35, y: 10, z: 20), Vec3(x: 16, y: 16, z: 16), 1000) }
        return value
    }

    /// A caixa em que os cortes são feitos: pontos por linha, linhas, cortes, o primeiro ponto e os três passos, em mm.
    struct Box {
        var size: (Int, Int, Int)
        var origin: Vec3
        var along: Vec3
        var down: Vec3
        var step: Vec3

        /// Cortes axiais de baixo para cima, da altura `slices.lowerBound` à outra.
        static func axial(_ slices: ClosedRange<Double> = -96...84, every gap: Double = 5) -> Box {
            Box(size: (42, 48, Int((slices.upperBound - slices.lowerBound) / gap)), origin: Vec3(x: -102, y: -117, z: slices.lowerBound),
                along: Vec3(x: 5, y: 0, z: 0), down: Vec3(x: 0, y: 5, z: 0), step: Vec3(x: 0, y: 0, z: gap))
        }

        /// Cortes axiais com o gantry inclinado: o plano da imagem gira em torno do eixo X, e a mesa anda como sempre.
        static func tilted(_ degrees: Double, every gap: Double = 2.5) -> Box {
            let angle = degrees * .pi / 180, along = Vec3(x: 5, y: 0, z: 0), down = Vec3(x: 0, y: 5 * cos(angle), z: 5 * sin(angle))
            return Box(size: (42, 48, Int(250 / gap)), origin: Vec3(x: 0, y: 0, z: -130) - along * 20.5 - down * 23.5, along: along, down: down,
                       step: Vec3(x: 0, y: 0, z: gap))
        }

        /// Como o IsiX deixa os cortes depois de corrigir a inclinação: no mesmo plano, empilhados na perpendicular a partir do que está no meio.
        var straightened: Box {
            let across = along.cross(down), normal = across * (1 / across.length), middle = Double(size.2 / 2), next = normal * step.dot(normal)
            return Box(size: size, origin: origin + step * middle - next * middle, along: along, down: down, step: next)
        }

        static let sagittal = Box(size: (48, 40, 38), origin: Vec3(x: 95, y: -117, z: 92), along: Vec3(x: 0, y: 5, z: 0), down: Vec3(x: 0, y: 0, z: -5),
                                  step: Vec3(x: -5, y: 0, z: 0))
    }

    /// Os pontos de um corte. O grão não é igual em nenhum deles.
    func pixels(_ box: Box, slice: Int) -> [Float] {
        let back = place.inverse
        var pixels: [Float] = []
        pixels.reserveCapacity(box.size.0 * box.size.1)
        for y in 0..<box.size.1 {
            let line = box.origin + box.down * Double(y) + box.step * Double(slice)
            for x in 0..<box.size.0 {
                let signal = value(back.apply(line + box.along * Double(x))) * gain + Float((x * 7 + y * 13 + slice * 5) % 11)
                let side = Double(x) - Double(box.size.0 - 1) / 2, height = Double(y) - Double(box.size.1 - 1) / 2
                let isOutside = (side * side + height * height).squareRoot() > Double(min(box.size.0, box.size.1)) / 2
                pixels.append(isCT ? (isOutside ? -2048 : signal * 1.7 - 1000) : signal)
            }
        }
        return pixels
    }

    func volume(_ box: Box) -> CoarseVolume? {
        guard var builder = CoarseVolumeBuilder(width: box.size.0, height: box.size.1, columnSpacing: box.along.length, rowSpacing: box.down.length,
                                                position: box.origin, rowDirection: box.along * (1 / box.along.length),
                                                columnDirection: box.down * (1 / box.down.length), step: box.step) else { return nil }
        for slice in 0..<box.size.2 { builder.add(pixels(box, slice: slice)) }
        return builder.result
    }

    /// Os mesmos cortes como o IsiX os entrega.
    func slices(_ box: Box) throws -> [(geometry: IsiXImageGeometry, pixels: IsiXPixelData)] {
        func vector(_ v: Vec3) -> IsiXVector3 { IsiXVector3(x: v.x, y: v.y, z: v.z) }
        return try (0..<box.size.2).map { slice in
            (IsiXImageGeometry(columns: box.size.0, rows: box.size.1, columnSpacing: box.along.length, rowSpacing: box.down.length,
                               imagePosition: vector(box.origin + box.step * Double(slice)), rowDirection: vector(box.along * (1 / box.along.length)),
                               columnDirection: vector(box.down * (1 / box.down.length)), sliceThickness: box.step.length, sliceInterval: box.step.length,
                               sliceLocation: 0),
             .float32(try IsiXPixelBuffer(width: box.size.0, height: box.size.1, samples: pixels(box, slice: slice))))
        }
    }
}
