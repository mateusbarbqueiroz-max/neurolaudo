//  NeuroLaudo — onde estão os cortes de uma série no paciente, também quando cada bloco do axial tem a inclinação do seu disco.

import Foundation

/// Onde está cada corte de uma série: o meio da imagem e a normal. O canto não serve: em um corte inclinado, sobe ou desce vários
/// milímetros.
struct SlicePlanes: Equatable, Sendable {
    var centers: [Vec3]
    var normals: [Vec3]

    /// A direção da pilha: a média das normais, porque na coluna cada bloco do axial tem a inclinação do seu disco.
    var direction: Vec3? { Self.mean(stack.map { normals[$0] }) }

    private static func mean(_ normals: [Vec3]) -> Vec3? {
        let sum = normals.reduce(Vec3(x: 0, y: 0, z: 0), +)
        return sum.length > 0.1 * Double(normals.count) ? sum * (1 / sum.length) : nil
    }

    /// Os cortes da pilha. As reformatações da GE, de TC e de RM, trazem antes deles uma imagem de referência em outro plano, que não é um
    /// nível. Com muitas imagens em outros planos (um localizador, um MIP que gira) não há uma pilha, e valem todas.
    var stack: [Int] {
        guard let main = Self.mean(normals) else { return Array(normals.indices) }
        let own = normals.indices.filter { Self.tilt(normals[$0], main) < Self.sameWay }
        return normals.count - own.count <= max(1, normals.count / 10) ? own : Array(normals.indices)
    }

    /// A altura de cada corte na direção dada, em mm; o que não é um corte da pilha fica longe de tudo.
    func levels(along direction: Vec3) -> [Double] {
        var levels = [Double](repeating: .infinity, count: centers.count)
        for slice in stack { levels[slice] = centers[slice].dot(direction) }
        return levels
    }

    /// O corte no mesmo lugar que um de outra série do exame, que passa por `point` com a normal `normal`. `nil` se nenhum passa perto.
    func slice(through point: Vec3, like normal: Vec3) -> Int? {
        let near = stack.map { (slice: $0, tilt: Self.tilt(normals[$0], normal), distance: abs((point - centers[$0]).dot(normals[$0]))) }
            .filter { $0.tilt < Self.sameWay && $0.distance <= 10 }
        // Atrás, os blocos de dois discos vizinhos se cruzam: dois graus de diferença pesam como um milímetro.
        return near.min { $0.distance + $0.tilt / 2 < $1.distance + $1.tilt / 2 }?.slice
    }

    /// Até este ângulo, em graus, dois cortes são do mesmo plano: axial com axial, mesmo inclinados.
    static let sameWay = 45.0

    /// O ângulo entre dois cortes, em graus.
    static func tilt(_ a: Vec3, _ b: Vec3) -> Double { acos(min(1, abs(a.dot(b)))) * 180 / .pi }

    /// Um grupo de cortes paralelos e seguidos.
    struct Block: Equatable, Sendable {
        /// Do mais baixo ao mais alto na direção de `normal`.
        var slices: [Int]
        /// Distância de cada um ao meio do bloco, em mm.
        var depths: [Double]
        var normal: Vec3

        var extent: Double { (depths.last ?? 0) - (depths.first ?? 0) }
    }

    /// Um bloco mais comprido que isto, em mm, passa por mais de um disco e não está centrado em nenhum.
    private static let oneDisc = 30.0

    /// Os blocos da série; um só se os cortes são todos paralelos e seguidos.
    var blocks: [Block] {
        var groups: [(normal: Vec3, slices: [Int])] = []
        for slice in stack {
            let normal = normals[slice]
            if let same = groups.firstIndex(where: { $0.normal.dot(normal) > 0.9998 }) { groups[same].slices.append(slice) } else { groups.append((normal, [slice])) }
        }
        return groups.flatMap { group -> [Block] in
            let sorted = group.slices.map { (slice: $0, depth: centers[$0].dot(group.normal)) }.sorted { ($0.depth, $0.slice) < ($1.depth, $1.slice) }
            let gaps = zip(sorted.dropFirst(), sorted).map { $0.depth - $1.depth }, steps = gaps.filter { $0 > 0.05 }.sorted()
            let widest = steps.isEmpty ? .infinity : 1.6 * steps[(steps.count - 1) / 2]
            var parts: [[(slice: Int, depth: Double)]] = [[]]
            for (index, item) in sorted.enumerated() {
                if index > 0, gaps[index - 1] > widest { parts.append([]) }
                parts[parts.count - 1].append(item)
            }
            return parts.filter { !$0.isEmpty }.map { part in
                let middle = (part[0].depth + part[part.count - 1].depth) / 2
                return Block(slices: part.map(\.slice), depths: part.map { $0.depth - middle }, normal: group.normal)
            }
        }
    }

    /// Se os cortes não são todos paralelos: um axial em blocos, cada um com a inclinação do seu disco.
    private var isTilted: Bool {
        let own = stack
        return own.contains { Self.tilt(normals[$0], normals[own[0]]) > 3 }
    }

    /// Os pares de cortes entre um axial em blocos e o de outro exame em uma pilha reta. O técnico centra cada bloco no disco, e dali se sabe
    /// que corte da pilha passa no mesmo lugar; o meio da pilha pode estar longe da coluna. `shift`: quanto somar à posição de um ponto deste
    /// exame para achar o mesmo ponto no outro. `nil` se os dois são do mesmo tipo.
    func pairs(with other: SlicePlanes, shift: Vec3) -> BlockTwins? {
        guard isTilted != other.isTilted else { return nil }
        guard isTilted else { return other.pairs(with: self, shift: shift * -1).map { BlockTwins(prior: $0.current, current: $0.prior) } }
        /// O mais perto, até 10 mm.
        func nearest(_ slices: [Int], _ distance: (Int) -> Double) -> Int? {
            slices.map { (slice: $0, distance: distance($0)) }.filter { $0.distance <= 10 }.min { $0.distance < $1.distance }?.slice
        }
        func distance(_ slice: Int, _ plane: Int) -> Double { abs((centers[slice] + shift - other.centers[plane]).dot(other.normals[plane])) }
        var twins = BlockTwins(prior: [:], current: [:])
        let own = stack, others = other.stack
        for slice in own { twins.prior[slice] = nearest(others) { distance(slice, $0) } }
        for plane in others { twins.current[plane] = nearest(own) { distance($0, plane) } }
        return twins
    }

    /// Para cada corte, o de `other` no mesmo lugar do bloco. O técnico centra cada bloco em um disco, nos dois exames; a inclinação e o
    /// centro da imagem variam, e com eles a posição em milímetros. `offset`: quanto o outro exame está adiante na `direction`, para achar
    /// o bloco. Sem os cortes de um disco que o outro exame não cobre; vazio se não são blocos.
    func twins(in other: SlicePlanes, direction: Vec3, offset: Double) -> [Int: Int] {
        let own = blocks.filter { $0.extent <= Self.oneDisc }, others = other.blocks.filter { $0.extent <= Self.oneDisc }
        guard own.count > 1, others.count > 1 else { return [:] }
        func height(_ block: Block, _ planes: SlicePlanes) -> Double {
            block.slices.reduce(0) { $0 + planes.centers[$1].dot(direction) } / Double(block.slices.count)
        }
        let heights = others.map { height($0, other) }
        var twins: [Int: Int] = [:]
        for block in own {
            let wanted = height(block, self) + offset
            // Entre blocos na mesma altura, como as vistas de um MIP que gira em torno da cabeça, vale o de ângulo mais próximo.
            let nearby = zip(others, heights).map { (block: $0, distance: abs($1 - wanted), cosine: $0.normal.dot(block.normal)) }
                .filter { $0.distance <= 12 && $0.cosine > 0.85 }
            guard let twin = nearby.min(by: { $0.distance - 20 * $0.cosine < $1.distance - 20 * $1.cosine })?.block else { continue }
            for (slice, depth) in zip(block.slices, block.depths) {
                twins[slice] = zip(twin.slices, twin.depths).min { abs($0.1 - depth) < abs($1.1 - depth) }?.0
            }
        }
        return twins
    }
}

extension SlicePlanes {
    /// Uma série que é um volume, e não só uma pilha de cortes.
    struct Volume: Equatable, Sendable {
        /// Os cortes, na ordem em que estão no espaço.
        var slices: [Int]
        /// De um corte ao seguinte.
        var step: Vec3
        /// Quantos graus esse caminho foge da perpendicular aos cortes: a inclinação do gantry.
        var tilt: Double
        /// Sem correção a fazer: o IsiX abre o MPR sem perguntar nada, e os planos não saem tortos.
        var isStraight: Bool { tilt < SlicePlanes.straight }
    }

    /// Mais espaçados que isto, em mm, os cortes dão um MPR em degraus.
    static let thinMM = 2.5
    /// Mais espaçados que isto, em mm, sobra cabeça demais entre um corte e o seguinte para saber onde ela está.
    static let thickMM = 8.0
    /// Um bloco mais fino que isto, em mm, não diz que parte da cabeça mostra.
    private static let leastMM = 30.0
    /// O mesmo em cortes grossos, que dizem menos.
    private static let leastThickMM = 90.0
    /// O que o IsiX aceita, em graus, sem perguntar se corrige a inclinação do gantry.
    private static let straight = 0.2
    /// Nenhum gantry se inclina mais do que isto, em graus.
    private static let mostTilt = 35.0

    /// A série como um volume: cortes finos, paralelos e à mesma distância um do outro, com ou sem inclinação do gantry. É o que o IsiX exige
    /// para abrir um MPR que sirva. `pixel`: lado do pixel, em mm. `upTo`: a maior distância entre dois cortes; em cortes grossos, para achar a
    /// cabeça, e não para um MPR. `nil` nas outras séries.
    func volume(pixel: Double, upTo widest: Double = thinMM) -> Volume? {
        func lean(_ a: Vec3, _ b: Vec3) -> Double { atan2(a.cross(b).length, abs(a.dot(b))) * 180 / .pi }
        let own = stack
        guard own.count > 10, centers.count - own.count <= 1 else { return nil }
        let normal = normals[own[0]], sorted = own.sorted { centers[$0].dot(normal) < centers[$1].dot(normal) }
        let start = centers[sorted[0]], span = centers[sorted[sorted.count - 1]] - start
        let step = span * (1 / Double(sorted.count - 1)), gap = step.length, tilt = lean(step, normal)
        guard span.length >= (widest > Self.thinMM ? Self.leastThickMM : Self.leastMM), gap <= widest, tilt < Self.mostTilt,
              own.allSatisfy({ lean(normals[$0], normal) < Self.straight }) else { return nil }
        for (index, slice) in sorted.enumerated() {
            guard (centers[slice] - start - step * Double(index)).length <= pixel / 2 else { return nil }
            guard index > 0 else { continue }
            guard abs((centers[slice] - centers[sorted[index - 1]]).length - gap) <= 0.1 * gap else { return nil }
        }
        return Volume(slices: sorted, step: step, tilt: tilt)
    }
}

/// Os cortes no mesmo lugar do bloco em dois exames: por corte do atual, o do anterior, e o contrário.
struct BlockTwins: Equatable, Sendable {
    var prior: [Int: Int]
    var current: [Int: Int]
}
