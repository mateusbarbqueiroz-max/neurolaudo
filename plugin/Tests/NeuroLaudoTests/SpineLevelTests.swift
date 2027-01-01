import XCTest
@testable import NeuroLaudo

/// Os níveis da coluna: o nome de cada disco marcado e o nível em que cada corte está.
final class SpineLevelTests: XCTestCase {
    /// Uma coluna lombar com lordose, de T12-L1 a L5-S1, com 36 mm entre os discos e o sacro inclinado.
    private let lumbar = [Vec3(x: 0, y: 10, z: 180), Vec3(x: 0, y: 4, z: 145), Vec3(x: 0, y: 0, z: 109), Vec3(x: 0, y: 1, z: 73),
                          Vec3(x: 0, y: 6, z: 38), Vec3(x: 0, y: 22, z: 6)]

    private func marked(_ points: [Vec3], first: DiscLevel = .l5s1) -> SpineLevels {
        var levels = SpineLevels(first: first)
        for point in points { XCTAssertTrue(levels.mark(point)) }
        return levels
    }

    private func names(_ levels: SpineLevels) -> [String] { levels.discs.map(\.level.name) }

    /// O nível de um corte horizontal na altura `z`.
    private func label(_ levels: SpineLevels, z: Double) -> String? {
        levels.label(origin: Vec3(x: -100, y: -100, z: z), normal: Vec3(x: 0, y: 0, z: 1), center: Vec3(x: 0, y: 0, z: z))
    }

    // MARK: nomes

    func testNamesOfTheLevels() {
        XCTAssertEqual(DiscLevel.all.count, 24)
        XCTAssertEqual(DiscLevel.all.first?.name, "C2-C3")
        XCTAssertEqual(DiscLevel.all.last?.name, "S1-S2")
        XCTAssertEqual(DiscLevel.l5s1.name, "L5-S1")
        XCTAssertEqual([4, 5, 6, 16, 17, 18].map { DiscLevel(index: $0).name }, ["C6-C7", "C7-T1", "T1-T2", "T11-T12", "T12-L1", "L1-L2"])
    }

    /// A ordem dos cliques não importa: o nome vem da posição em relação ao primeiro.
    func testNamesComeFromThePlaceAndNotFromTheOrder() {
        let up = [lumbar[5], lumbar[4], lumbar[3], lumbar[2], lumbar[1], lumbar[0]], expected = ["T12-L1", "L1-L2", "L2-L3", "L3-L4", "L4-L5", "L5-S1"]
        XCTAssertEqual(names(marked(up)), expected)
        XCTAssertEqual(names(marked([lumbar[5], lumbar[1], lumbar[3], lumbar[0], lumbar[4], lumbar[2]])), expected)
        // Um disco esquecido e marcado depois acerta o nome dos outros.
        var levels = marked([lumbar[5], lumbar[4], lumbar[2]])
        XCTAssertEqual(names(levels), ["L3-L4", "L4-L5", "L5-S1"])
        levels.mark(lumbar[3])
        XCTAssertEqual(names(levels), ["L2-L3", "L3-L4", "L4-L5", "L5-S1"])
        // Cervical, de cima para baixo.
        let cervical = (0..<6).map { Vec3(x: 0, y: 0, z: 100 - 17 * Double($0)) }
        XCTAssertEqual(names(marked(cervical, first: .c2c3)), ["C2-C3", "C3-C4", "C4-C5", "C5-C6", "C6-C7", "C7-T1"])
    }

    func testChangingTheNameOfTheFirst() {
        var levels = marked([lumbar[5], lumbar[4]])
        levels.shift(-1)
        XCTAssertEqual(names(levels), ["L3-L4", "L4-L5"])
        levels.shift(2)
        XCTAssertEqual(names(levels), ["L5-S1", "S1-S2"])
        levels.shift(1)
        XCTAssertEqual(names(levels), ["L5-S1", "S1-S2"], "não há mais nomes para baixo")
        var cervical = marked([Vec3(x: 0, y: 0, z: 100)], first: .c2c3)
        cervical.shift(-1)
        XCTAssertEqual(names(cervical), ["C2-C3"])
        // Um clique acima de C2-C3: o primeiro é que não era C2-C3.
        XCTAssertTrue(cervical.mark(Vec3(x: 0, y: 0, z: 117)))
        XCTAssertEqual(names(cervical), ["C2-C3", "C3-C4"])
        // Abaixo de S1-S2 não há disco.
        var sacral = marked([lumbar[5]])
        XCTAssertTrue(sacral.mark(Vec3(x: 0, y: 40, z: -20)))
        XCTAssertFalse(sacral.mark(Vec3(x: 0, y: 60, z: -45)))
        XCTAssertEqual(names(sacral), ["L5-S1", "S1-S2"])
    }

    /// Um clique em cima de um disco já marcado o acerta, em vez de marcar outro.
    func testMovingAndUndoing() {
        var levels = marked([lumbar[5], lumbar[4]])
        XCTAssertTrue(levels.mark(Vec3(x: 0, y: 8, z: 33)))
        XCTAssertEqual(levels.discs.map(\.point), [Vec3(x: 0, y: 8, z: 33), lumbar[5]])
        levels.undo()
        XCTAssertEqual(levels.discs.map(\.point), [lumbar[4], lumbar[5]])
        levels.undo()
        XCTAssertEqual(names(levels), ["L5-S1"])
        levels.undo()
        levels.undo()
        XCTAssertTrue(levels.discs.isEmpty)
        // Na cervical os discos são mais próximos.
        let neighbours = [Vec3(x: 0, y: 0, z: 100), Vec3(x: 0, y: 0, z: 85)]
        XCTAssertEqual(names(marked(neighbours, first: .c2c3)), ["C2-C3", "C3-C4"])
    }

    /// O mesmo disco clicado em outro corte sagital, ao lado do meio, é o mesmo disco.
    func testTheSameDiscOnAnotherSagittalSlice() {
        var levels = marked([lumbar[5], lumbar[4]])
        XCTAssertTrue(levels.mark(Vec3(x: 16, y: 2, z: 41)))
        XCTAssertEqual(names(levels), ["L4-L5", "L5-S1"])
        XCTAssertEqual(levels.discs.first?.point.x, 16)
    }

    /// Em outra parte da coluna, a contagem recomeça de outro disco.
    func testStartingFromAnotherPart() {
        var levels = marked([lumbar[5], lumbar[4]], first: .c2c3)
        XCTAssertEqual(names(levels), ["C2-C3", "C3-C4"])
        levels.start(at: .l5s1)
        XCTAssertEqual(names(levels), ["L4-L5", "L5-S1"], "o primeiro clique é que é L5-S1")
        XCTAssertEqual(levels.distance(to: lumbar[3]) ?? 9, 1, accuracy: 0.15)
        XCTAssertEqual(levels.distance(to: lumbar[3] + Vec3(x: 30, y: 0, z: 0)) ?? 9, 1, accuracy: 0.15, "em outro corte sagital")
        XCTAssertEqual(levels.distance(to: lumbar[0]) ?? 0, 4, accuracy: 0.4)
        XCTAssertNil(SpineLevels(first: .l5s1).distance(to: lumbar[5]))
    }

    // MARK: o nível de um corte

    func testLevelOfAnAxialSlice() {
        let levels = marked(lumbar.reversed())
        for (z, expected) in [(38.0, "L4-L5"), (42.5, "L4-L5"), (33.5, "L4-L5"), (55, "L4"), (73, "L3-L4"), (20, "L5"), (6, "L5-S1"), (180, "T12-L1")] {
            XCTAssertEqual(label(levels, z: z), expected, "z = \(z)")
        }
        // Um pouco além dos discos marcados ainda se sabe a vértebra; mais longe, não.
        XCTAssertEqual(label(levels, z: 195), "T12")
        XCTAssertEqual(label(levels, z: -8), "S1")
        XCTAssertNil(label(levels, z: 230))
        XCTAssertNil(label(levels, z: -60))
        XCTAssertNil(label(SpineLevels(first: .l5s1), z: 0))
    }

    /// O bloco inclinado no disco: longe da coluna, o plano dele passa na altura de outra vértebra.
    func testLevelOfATiltedSlice() {
        let levels = marked(lumbar.reversed()), angle = 40.0 * .pi / 180
        // Plano pelo disco L5-S1, com a frente mais baixa que as costas.
        let normal = Vec3(x: 0, y: -sin(angle), z: cos(angle))
        XCTAssertEqual(levels.label(origin: lumbar[5] + Vec3(x: -90, y: 0, z: 0), normal: normal, center: lumbar[5]), "L5-S1")
        XCTAssertEqual(levels.label(origin: lumbar[5] + normal * 14, normal: normal, center: lumbar[5] + normal * 14), "L5")
        XCTAssertEqual(levels.label(origin: lumbar[5], normal: normal * -1, center: lumbar[5]), "L5-S1", "o lado da normal não importa")
        XCTAssertEqual(levels.label(origin: lumbar[4], normal: normal, center: lumbar[4]), "L4-L5")
    }

    func testOnlyOneDisc() {
        let levels = marked([lumbar[5]])
        XCTAssertEqual(label(levels, z: 6), "L5-S1")
        XCTAssertEqual(label(levels, z: 18), "L5")
        XCTAssertNil(label(levels, z: 42), "o disco de cima não foi marcado")
        XCTAssertEqual(label(levels, z: -8), "S1")
    }

    func testAboveC2C3() {
        let levels = marked([Vec3(x: 0, y: 0, z: 100), Vec3(x: 0, y: 0, z: 83)], first: .c2c3)
        XCTAssertEqual(label(levels, z: 112), "C2")
        XCTAssertEqual(label(levels, z: 130), "C1-C2")
        XCTAssertNil(label(levels, z: 150))
    }

    /// Sagital e coronal não têm um nível: neles se escreve o nome de cada disco, ao lado da coluna.
    func testLongitudinalSlices() {
        let levels = marked(lumbar.reversed())
        let sagittal = (origin: Vec3(x: 12, y: -100, z: 200), normal: Vec3(x: 1, y: 0, z: 0)), coronal = (origin: Vec3(x: -100, y: 6, z: 200), normal: Vec3(x: 0, y: 1, z: 0))
        XCTAssertNil(levels.label(origin: sagittal.origin, normal: sagittal.normal, center: Vec3(x: 12, y: 0, z: 90)))
        XCTAssertNil(levels.label(origin: coronal.origin, normal: coronal.normal, center: Vec3(x: 0, y: 6, z: 90)))
        let beside = levels.sideLabels(origin: sagittal.origin, normal: sagittal.normal)
        XCTAssertEqual(beside.map(\.text), ["T12-L1", "L1-L2", "L2-L3", "L3-L4", "L4-L5", "L5-S1"])
        XCTAssertEqual(beside[4].disc, Vec3(x: 12, y: 6, z: 38), "no plano do corte")
        XCTAssertEqual(beside[4].place.x, 12, accuracy: 1e-9)
        XCTAssertEqual(beside[4].place.y, 6 - 20.5, accuracy: 1, "na frente do disco")
        XCTAssertEqual(beside[4].place.z, 38, accuracy: 1e-9)
        let across = levels.sideLabels(origin: coronal.origin, normal: coronal.normal)
        XCTAssertEqual(across[4].place.x, 28, accuracy: 1, "ao lado do corpo vertebral")
        XCTAssertTrue(levels.sideLabels(origin: Vec3(x: 0, y: 0, z: 38), normal: Vec3(x: 0, y: 0, z: 1)).isEmpty, "no axial, não")
    }

    /// O axial de uma lombar de verdade: blocos de quatro cortes, cada bloco no plano do disco dele (a mesma coluna do exame sintético
    /// `rm-lombar-curva`).
    func testBlocksOfSlicesAlongEachDisc() {
        let discs: [(y: Double, z: Double, degrees: Double)] = [(26.8, -77.9, 31.7), (9.4, -44.0, 22.8), (-2.6, -7.7, 13.8), (-8.8, 29.9, 4.9), (-9.0, 68.0, -4.0)]
        let levels = marked(discs.map { Vec3(x: 0, y: $0.y, z: $0.z) })
        var seen: [String?] = []
        for disc in discs {
            let angle = disc.degrees * .pi / 180, normal = Vec3(x: 0, y: -sin(angle), z: cos(angle)), behind = Vec3(x: 0, y: cos(angle), z: sin(angle))
            for step in [-7.5, -2.5, 2.5, 7.5] {
                // O meio da imagem cai no canal, atrás do disco.
                let center = Vec3(x: 0, y: disc.y, z: disc.z) + normal * step + behind * 25
                seen.append(levels.label(origin: center + behind * -100 + Vec3(x: -100, y: 0, z: 0), normal: normal, center: center))
            }
        }
        XCTAssertEqual(seen, ["S1", "L5-S1", "L5-S1", "L5", "L5", "L4-L5", "L4-L5", "L4", "L4", "L3-L4", "L3-L4", "L3",
                              "L3", "L2-L3", "L2-L3", "L2", "L2", "L1-L2", "L1-L2", "L1"])
    }

    // MARK: um disco esquecido

    func testMissingDisc() {
        XCTAssertNil(marked(lumbar.reversed()).missing)
        let levels = marked([lumbar[5], lumbar[4], lumbar[2], lumbar[1]])
        XCTAssertEqual(levels.missing.map { "\($0.above.name) \($0.below.name)" }, "L3-L4 L4-L5")
        // Com dois cliques só, vale a distância habitual.
        XCTAssertNotNil(marked([lumbar[5], lumbar[3]]).missing)
        XCTAssertNotNil(marked([Vec3(x: 0, y: 0, z: 100), Vec3(x: 0, y: 0, z: 66)], first: .c2c3).missing)
        // Na coluna inteira, os discos da cervical são muito mais próximos que os da lombar.
        var whole = [Vec3(x: 0, y: 0, z: 0)]
        for index in stride(from: DiscLevel.l5s1.index - 1, through: 0, by: -1) {
            whole.append(Vec3(x: 0, y: 0, z: (whole.last?.z ?? 0) + DiscLevel(index: index).spacingMM * 1.08))
        }
        XCTAssertEqual(names(marked(whole)).first, "C2-C3")
        XCTAssertNil(marked(whole).missing)
        whole.remove(at: 19)
        XCTAssertNotNil(marked(whole).missing, "um disco da cervical")
        // Em uma pessoa menor, a mediana das distâncias diz.
        let small = [0.0, 25, 50, 100, 125].map { Vec3(x: 0, y: 0, z: $0) }
        XCTAssertNotNil(marked(small).missing)
        XCTAssertNil(marked([0.0, 25, 50, 75, 100].map { Vec3(x: 0, y: 0, z: $0) }).missing)
    }

    /// Passado o intervalo em que parece faltar um disco, contando do primeiro clique, os nomes podem estar um nível errados.
    func testNamesPastAGapAreDoubtful() {
        let sagittal = (origin: Vec3(x: 0, y: -100, z: 250), normal: Vec3(x: 1, y: 0, z: 0))
        func side(_ levels: SpineLevels) -> [String] { levels.sideLabels(origin: sagittal.origin, normal: sagittal.normal).map(\.text) }
        // L5-S1 e L4-L5; o L3-L4 (z = 73) foi esquecido.
        let up = marked([lumbar[5], lumbar[4], lumbar[2], lumbar[1]])
        XCTAssertEqual([6.0, 22, 38, 60, 109, 127, 145, 165].map { label(up, z: $0) }, ["L5-S1", "L5", "L4-L5", "L4?", "L3-L4?", "L3?", "L2-L3?", "L2?"])
        XCTAssertEqual(side(up), ["L2-L3?", "L3-L4?", "L4-L5", "L5-S1"])
        // De cima para baixo, os duvidosos são os de baixo.
        let down = marked([lumbar[0], lumbar[1], lumbar[3], lumbar[4]], first: .t12l1)
        XCTAssertEqual(side(down), ["T12-L1", "L1-L2", "L2-L3?", "L3-L4?"])
        XCTAssertEqual([200.0, 160, 90, 55, 20].map { label(down, z: $0) }, ["T12", "L1", "L2?", "L3?", "L4?"])
        // Marcado o que faltava, a dúvida some.
        var levels = up
        levels.mark(lumbar[3])
        XCTAssertEqual(side(levels), ["L1-L2", "L2-L3", "L3-L4", "L4-L5", "L5-S1"])
        XCTAssertEqual(label(levels, z: 60), "L4")
    }
}
