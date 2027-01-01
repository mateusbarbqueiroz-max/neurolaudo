import XCTest
@testable import NeuroLaudo

/// "Medir" reconhece a medida pelo número, pela direção e pelo tamanho das linhas.
final class SmartMeasureTests: XCTestCase {
    /// Linha no plano axial, em milímetros do paciente (x: esquerda; y: para trás).
    private func line(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double, z: Double = 0) -> Segment {
        Segment(start: Vec3(x: x0, y: y0, z: z), end: Vec3(x: x1, y: y1, z: z))
    }

    /// Linha no plano sagital (y e z).
    private func sagittal(_ y0: Double, _ z0: Double, _ y1: Double, _ z1: Double) -> Segment {
        Segment(start: Vec3(x: 0, y: y0, z: z0), end: Vec3(x: 0, y: y1, z: z1))
    }

    func testLineAndPointIsMidlineShift() {
        let septum = [Vec3(x: 6, y: 0, z: 0)]
        XCTAssertEqual(MeasureGuess.of([line(0, -70, 0, 70)], points: septum, plane: .axial), .midline)
        XCTAssertEqual(MeasureGuess.of([line(0, -40, 2, 45)], points: septum, plane: nil), .midline)
        // No coronal, a linha vai de cima para baixo; no da coluna, ela é outra coisa.
        let falx = Segment(start: Vec3(x: 2, y: 0, z: 60), end: Vec3(x: 0, y: 0, z: -40)), short = Segment(start: Vec3(x: 1, y: 0, z: 10), end: Vec3(x: 9, y: 0, z: 10))
        XCTAssertEqual(MeasureGuess.of([falx], points: septum, plane: .coronal), .midline)
        XCTAssertEqual(MeasureGuess.of([falx, short], plane: .coronal), .midline)
        XCTAssertNil(MeasureGuess.of([falx], points: septum, plane: .coronal, regions: [.spine]))
        // Cabeça fora do centro da mesa: vale o centro da imagem. Longe dos dois, é uma coleção junto da tábua óssea.
        XCTAssertEqual(MeasureGuess.of([line(60, -70, 60, 70), line(60, 0, 68, 0)], plane: .axial, middle: Vec3(x: 55, y: 0, z: 0)), .midline)
        XCTAssertEqual(MeasureGuess.of([line(60, -60, 60, 60), line(55, 0, 68, 0)], plane: .axial, middle: Vec3(x: 5, y: 0, z: 0)), .lesion)
        XCTAssertEqual(MeasureGuess.of([line(60, -60, 60, 60)], plane: .axial), .lesion)
        // Uma lesão grande perto do meio, com dois diâmetros que se cruzam.
        XCTAssertEqual(MeasureGuess.of([line(10, -47, 10, 48), line(-8, 0, 28, 0)], plane: .axial), .lesion)
        // Um ponto solto perto de uma lesão.
        XCTAssertEqual(MeasureGuess.of([line(20, 0, 42, 0)], points: septum, plane: .axial), .lesion)
        XCTAssertNil(MeasureGuess.of([line(-35, 0, 35, 0)], points: septum, plane: .axial), "longa e atravessada")
    }

    func testLongAnteroposteriorLineWithShortTransverseLineIsMidlineShift() {
        XCTAssertEqual(MeasureGuess.of([line(0, -70, 0, 70), line(0, 5, 8, 5)], plane: .axial), .midline)
    }

    func testTwoParallelTransverseLinesAreEvans() {
        XCTAssertEqual(MeasureGuess.of([line(-18, -30, 18, -30), line(-66, -10, 66, -8)], plane: .axial), .evans)
        XCTAssertNotEqual(MeasureGuess.of([line(-7, 0, 7, 0), line(-66, 5, 66, 5)], plane: .axial), .evans, "a largura dos caudados")
        // Lactente: crânio pequeno.
        XCTAssertEqual(MeasureGuess.of([line(-14, -20, 14, -20), line(-42, 0, 42, 0)], plane: .axial), .evans)
    }

    func testPerpendicularDiametersAreALesion() {
        XCTAssertEqual(MeasureGuess.of([line(20, 0, 43, 0), line(30, -9, 30, 9)], plane: .axial), .lesion)
        // Hematoma grande, com eixos perpendiculares: não é Evans.
        XCTAssertEqual(MeasureGuess.of([line(10, -40, 10, 40), line(0, 0, 50, 0)], plane: .axial), .lesion)
        XCTAssertEqual(MeasureGuess.of([line(20, 0, 24, 0)], plane: .axial), .lesion)
    }

    /// Linhas longe umas das outras são de lesões diferentes; as que se cruzam, ou quase, são da mesma.
    func testWhichLinesOfASliceAreOfTheSameLesion() {
        let long = line(0, 0, 40, 0), short = line(20, -15, 20, 15), far = line(20, 30, 32, 30), near = line(20, 6, 20, 24)
        XCTAssertNil(MeasureGuess.of([long, far], plane: .axial))
        XCTAssertNil(MeasureGuess.of([long, short, far], plane: .axial), "três diâmetros pedem dois planos")
        XCTAssertEqual(MeasureGuess.of([long, near], plane: .axial), .lesion, "sem se cruzar, mas perto")
        XCTAssertEqual(LesionResult.group(of: 0, in: [long, short, far]), [0, 1])
        XCTAssertEqual(LesionResult.group(of: 2, in: [long, short, far]), [2])
        XCTAssertEqual(LesionResult.group(of: 0, in: [long, near, far]), [0, 1])
        XCTAssertEqual(LesionResult.group(of: 0, in: [long, short, line(44, 10, 44, 20)]), [0, 1], "a que cruza vale mais que a que passa perto")
        XCTAssertNil(LesionResult.group(of: 0, in: [long, short, line(10, -10, 10, 10)]), "duas cruzam: não dá para saber")
    }

    func testFourSagittalLinesAreTheCorpusCallosum() {
        let lines = [sagittal(-35, 20, 35, 22), sagittal(-32, 15, -21, 15), sagittal(0, 28, 0, 34), sagittal(25, 15, 36, 15)]
        XCTAssertEqual(MeasureGuess.of(lines, plane: .sagittal), .callosal)
        XCTAssertNil(MeasureGuess.of(lines, plane: .axial), "quatro linhas em outro plano: não dá para saber")
    }

    func testUnclearDrawingsAreNotGuessed() {
        XCTAssertNil(MeasureGuess.of([], plane: .axial))
        XCTAssertNil(MeasureGuess.of([], points: [Vec3(x: 0, y: 0, z: 0)], plane: .axial))
        XCTAssertNil(MeasureGuess.of([line(0, 0, 5, 0), line(0, 0, 0, 5), line(0, 0, 4, 4), line(1, 0, 5, 0), line(2, 0, 5, 0)], plane: .axial))
        XCTAssertNil(MeasureGuess.of([line(0, 0, 5, 0)], points: [Vec3(x: 0, y: 0, z: 0), Vec3(x: 9, y: 0, z: 0)], plane: .axial))
        // Uma linha longa sozinha: pode ser a linha média sem o ponto.
        XCTAssertNil(MeasureGuess.of([line(0, -70, 0, 70)], plane: .axial))
    }

    // MARK: tamanho de lesão

    func testLesionSizes() throws {
        let two = try LesionResult(segments: [line(0, 0, 0, 18), line(0, 0, 23.4, 0)])
        XCTAssertEqual(two.fragment, "2,3 x 1,8 cm")
        XCTAssertNil(two.volumeML)
        XCTAssertEqual(two.styled(), [.sabin: "Lesão medindo 2,3 x 1,8 cm.", .dfStar: "Lesão: medindo 2,3 x 1,8 cm."])
        XCTAssertEqual(two.styled(number: 2)[.sabin], "Lesão 2 medindo 2,3 x 1,8 cm.")
        let one = try LesionResult(segments: [line(0, 0, 4, 0)])
        XCTAssertEqual(one.fragment, "0,4 cm")
        let three = try LesionResult(segments: [line(0, 0, 40, 0), line(0, 0, 0, 30), sagittal(0, 0, 0, 20)])
        XCTAssertEqual(three.fragment, "4,0 x 3,0 x 2,0 cm")
        XCTAssertEqual(try XCTUnwrap(three.volumeML), 12.48, accuracy: 0.001)
        XCTAssertNil(three.warning)
        XCTAssertThrowsError(try LesionResult(segments: [line(0, 0, 0, 0)]))
        XCTAssertThrowsError(try LesionResult(segments: []))
    }

    /// Uma linha e um ponto: a linha média no axial e no coronal; a de McRae, do básion ao opístio, no sagital.
    func testLineAndPointDependOnThePlane() {
        func line(_ y: Double, _ z: Double) -> [Segment] { [Segment(start: Vec3(x: 0, y: 0, z: 50), end: Vec3(x: 0, y: y, z: 50 + z))] }
        func point(_ z: Double) -> [Vec3] { [Vec3(x: 0, y: 18, z: 50 + z)] }
        XCTAssertEqual(MeasureGuess.of(line(35, 5), points: point(-7), plane: .sagittal), .tonsils)
        XCTAssertEqual(MeasureGuess.of(line(-35, 12), points: [Vec3(x: 0, y: -18, z: 48)], plane: .sagittal), .tonsils, "desenhada do opístio para o básion")
        XCTAssertEqual(MeasureGuess.of(line(35, 0), points: point(-38), plane: .sagittal), .tonsils, "até C3")
        XCTAssertNil(MeasureGuess.of(line(35, 0), points: point(40), plane: .sagittal), "um ponto no meio do encéfalo")
        XCTAssertNil(MeasureGuess.of(line(90, 0), points: point(-7), plane: .sagittal), "longa demais para o forame magno")
        XCTAssertNil(MeasureGuess.of(line(5, 35), points: point(-7), plane: .sagittal), "de pé")
        // Em vez do ponto, uma segunda linha da ponta da tonsila até a primeira, em "T". Os diâmetros de uma lesão se cruzam.
        func second(_ from: Double, _ to: Double) -> [Segment] {
            line(35, 0) + [Segment(start: Vec3(x: 0, y: 20, z: 50 + from), end: Vec3(x: 0, y: 21, z: 50 + to))]
        }
        XCTAssertEqual(MeasureGuess.of(second(-7, 0.5), plane: .sagittal), .tonsils)
        XCTAssertEqual(MeasureGuess.of(second(-1, 6), plane: .sagittal), .tonsils, "acima da linha")
        XCTAssertEqual(MeasureGuess.of(second(-7, 0), plane: .sagittal, regions: [.spine]), .tonsils)
        XCTAssertEqual(MeasureGuess.of(second(-9, 9), plane: .sagittal), .lesion)
        XCTAssertEqual(MeasureGuess.of(second(-14, -7), plane: .sagittal), .lesion, "longe da primeira")
        XCTAssertEqual(MeasureGuess.of(second(0, 20), plane: .sagittal), .lesion, "da base para cima")
        XCTAssertEqual(MeasureGuess.of(second(-7, 0), plane: .axial), .lesion)
        // No exame de crânio, o forame magno fica embaixo: uma linha deitada no alto é de uma lesão da convexidade.
        let low = Vec3(x: 0, y: 0, z: 130), high = Vec3(x: 0, y: 0, z: -30)
        XCTAssertEqual(MeasureGuess.of(second(-15, 0), plane: .sagittal, regions: [.brain], middle: low), .tonsils)
        XCTAssertEqual(MeasureGuess.of(second(-15, 0), plane: .sagittal, regions: [.brain], middle: high), .lesion)
        XCTAssertEqual(MeasureGuess.of(second(-15, 0), plane: .sagittal, regions: [.brain, .spine], middle: high), .tonsils)
    }

    /// O eixo que cruza o já medido, ou a altura em outro plano: a mesma lesão. O resto é outra medida.
    func testWhichLinesCompleteALesion() {
        let axial = Vec3(x: 0, y: 0, z: 1), coronal = Vec3(x: 0, y: -1, z: 0)
        func axis(_ a: (Double, Double, Double), _ b: (Double, Double, Double), _ normal: Vec3) -> LesionResult.Axis {
            (Segment(start: Vec3(x: a.0, y: a.1, z: a.2), end: Vec3(x: b.0, y: b.1, z: b.2)), normal)
        }
        let long = axis((-20, 0, 0), (20, 0, 0), axial), short = axis((0, -15, 0), (0, 15, 0), axial)
        let height = axis((2, 3, -12), (2, 3, 12), coronal)
        XCTAssertTrue(LesionResult.completes([long], with: [short]))
        XCTAssertTrue(LesionResult.completes([long, short], with: [height]))
        XCTAssertTrue(LesionResult.completes([long], with: [height]))
        XCTAssertTrue(LesionResult.completes([height], with: [long, short]), "a altura medida primeiro")
        XCTAssertTrue(LesionResult.completes([long, height], with: [short]), "um dos eixos refeito")
        XCTAssertFalse(LesionResult.completes([long], with: [axis((-10, -3, 0), (10, 3, 0), axial)]), "cruza, mas quase paralela")
        XCTAssertFalse(LesionResult.completes([long], with: [axis((0, 5, 0), (0, 25, 0), axial)]), "não cruza")
        XCTAssertFalse(LesionResult.completes([long], with: [axis((0, -15, 5), (0, 15, 5), axial)]), "em outro corte")
        XCTAssertFalse(LesionResult.completes([long, short], with: [axis((-9, -9, 0), (9, 9, 0), axial)]), "os dois eixos do corte já existem")
        XCTAssertFalse(LesionResult.completes([long, short], with: [axis((-12, 3, 1), (12, 3, 1), coronal)]), "o mesmo eixo, em outro plano")
        XCTAssertFalse(LesionResult.completes([long, short], with: [axis((40, 0, -12), (40, 0, 12), coronal)]), "a altura de outra lesão")
        XCTAssertFalse(LesionResult.completes([long, short, height], with: [height]), "quatro eixos")
        XCTAssertFalse(LesionResult.completes([], with: [long]))
        // Uma lesão alta, com os eixos do axial medidos perto do topo dela; e outra, logo acima.
        let tall = axis((2, 3, -52), (2, 3, 6), coronal), above = axis((2, 3, 17), (2, 3, 42), coronal)
        XCTAssertTrue(LesionResult.completes([long, short], with: [tall]))
        XCTAssertTrue(LesionResult.completes([tall], with: [long, short]))
        XCTAssertFalse(LesionResult.completes([long, short], with: [above]))
        // Perto da lesão já medida, uma linha que não a cruza é de outra; entre linhas novas, é o outro diâmetro.
        let beside = axis((0, 6, 0), (0, 24, 0), axial)
        XCTAssertFalse(LesionResult.completes([long], with: [beside]))
        XCTAssertTrue(LesionResult.completes([long], with: [beside], isMeasured: false))
        XCTAssertTrue(LesionResult.areOne([long, short, height]))
        XCTAssertTrue(LesionResult.areOne([long, short, tall]))
        XCTAssertFalse(LesionResult.areOne([long, short, above]))
    }

    func testTheSamePlace() {
        func place(_ z: Double, reach: Double, _ normal: Vec3 = Vec3(x: 0, y: 0, z: 1), isPlanar: Bool = false) -> MeasurePlace {
            MeasurePlace(center: Vec3(x: 0, y: 0, z: z), reach: reach, normal: normal, isPlanar: isPlanar)
        }
        XCTAssertEqual(LesionResult.reach([]), 7)
        XCTAssertTrue(place(0, reach: 7).isSame(as: place(6.5, reach: 7)), "uma lesão pequena, refeita no corte seguinte")
        XCTAssertFalse(place(0, reach: 7).isSame(as: place(9, reach: 8)))
        XCTAssertTrue(place(0, reach: 7).isSame(as: place(9, reach: 20)), "dentro da maior")
        let coronal = Vec3(x: 0, y: 1, z: 0), sagittal = Vec3(x: -1, y: 0, z: 0)
        XCTAssertTrue(place(0, reach: 20, coronal, isPlanar: true).isSame(as: place(5, reach: 20, coronal * -1, isPlanar: true)))
        XCTAssertFalse(place(0, reach: 20, coronal, isPlanar: true).isSame(as: place(5, reach: 20, sagittal, isPlanar: true)))
        XCTAssertTrue(place(0, reach: 20, coronal).isSame(as: place(5, reach: 20, sagittal)), "na lesão, o plano não importa")
    }

    func testLesionWarnsAboutObliqueAxes() throws {
        let oblique = try LesionResult(segments: [line(0, 0, 40, 0), line(0, 0, 30, 10)])
        XCTAssertTrue(try XCTUnwrap(oblique.warning).contains("perpendiculares"))
    }

    // MARK: NASCET

    private func nascet(_ lumen: Double, _ distal: Double, x: Double = -30) throws -> NascetResult {
        try NascetResult(line(x, 0, x + lumen, 0, z: 0), line(x, 0, x + distal, 0, z: 60))
    }

    func testNascetCategories() throws {
        XCTAssertEqual(try nascet(2.0, 5.0).percent, 60)
        XCTAssertEqual(try nascet(2.0, 5.0).sentences()[.dfStar],
                       "Artéria carótida interna direita: estenose entre 50-69% na bifurcação carotídea pelo critério NASCET.")
        XCTAssertEqual(try nascet(1.5, 5.0, x: 28).sentences()[.dfStar],
                       "Artéria carótida interna esquerda: estenose entre 70-99% na bifurcação carotídea pelo critério NASCET.")
        XCTAssertEqual(try nascet(3.5, 5.0).sentences()[.dfStar],
                       "Artéria carótida interna direita: estenose menor que 50% na bifurcação carotídea pelo critério NASCET.")
        XCTAssertEqual(try nascet(1.51, 5.0).percent, 70, "a categoria sai do valor arredondado, o mesmo que aparece na tela")
        XCTAssertEqual(try nascet(1.51, 5.0).grade, .severe)
        XCTAssertEqual(try nascet(2.49, 5.0).grade, .moderate)
        XCTAssertEqual(try nascet(2.0, 5.0).sentences()[.sabin],
                       "Estenose entre 50-69% na bifurcação carotídea direita pelo critério NASCET.")
    }

    /// Na suboclusão a carótida distal colapsa e a porcentagem engana para menos: não se calcula.
    func testNearOcclusionHasNoPercentage() throws {
        let r = try nascet(1.0, 2.4)
        XCTAssertTrue(r.suggestsNearOcclusion)
        XCTAssertFalse(try XCTUnwrap(r.sentences()[.dfStar]).contains("%"))
        XCTAssertTrue(r.summary.contains("suboclusão"))
        XCTAssertFalse(try nascet(1.0, 5.0).suggestsNearOcclusion)
        XCTAssertFalse(try nascet(2.0, 3.4).suggestsNearOcclusion)
    }

    /// Perto do meio não dá para dizer o lado: fica a lacuna, em vez de um lado errado.
    func testSideIsLeftBlankNearTheMiddle() throws {
        let r = try nascet(2.0, 5.0, x: -4)
        XCTAssertNil(r.side)
        XCTAssertEqual(r.sentences()[.dfStar], "Artéria carótida interna ___: estenose entre 50-69% na bifurcação carotídea pelo critério NASCET.")
        XCTAssertTrue(r.summary.contains("lado"))
    }

    func testNascetNeedsTwoLinesAtDifferentLevels() {
        XCTAssertThrowsError(try NascetResult(line(-30, 0, -30, 0), line(-30, 0, -25, 0, z: 50)))
    }
}

final class VisualScaleTests: XCTestCase {
    func testOnlyScoredScalesProduceSentences() {
        XCTAssertTrue(VisualScales().entries.isEmpty)
        var s = VisualScales()
        s.gca = 1
        XCTAssertEqual(s.entries.map { $0.sentence(for: .dfStar) }, ["Redução volumétrica encefálica: leve (GCA 1)."])
        XCTAssertEqual(s.entries.map { $0.sentence(for: .sabin) }, ["Redução volumétrica encefálica leve (GCA 1)."])
    }

    func testFazekas() {
        var s = VisualScales()
        s.fazekasPeriventricular = 2
        s.fazekasDeep = 1
        XCTAssertEqual(s.entries.map { $0.sentence(for: .sabin) },
                       ["Focos hiperintensos em T2/FLAIR na substância branca dos hemisférios cerebrais (Fazekas periventricular 2 e profunda 1)."])
        XCTAssertEqual(s.entries.map { $0.sentence(for: .dfStar) },
                       ["Substância branca: focos hiperintensos em T2/FLAIR (Fazekas periventricular 2 e profunda 1)."])
        s.fazekasPeriventricular = 0
        s.fazekasDeep = 0
        XCTAssertEqual(s.entries.map { $0.sentence(for: .dfStar) }, ["Substância branca: sem alterações de sinal significativas (Fazekas 0)."])
        s.fazekasDeep = nil
        XCTAssertEqual(s.entries.map { $0.sentence(for: .dfStar) }, ["Substância branca: sem alterações de sinal periventriculares (Fazekas periventricular 0)."])
    }

    func testKoedamAndMTA() {
        var s = VisualScales()
        s.koedamRight = 1
        s.koedamLeft = 2
        XCTAssertEqual(s.entries.map { $0.sentence(for: .sabin) }, ["Atrofia parietal posterior (escala de Koedam 1 à direita e 2 à esquerda)."])
        s.koedamRight = 0
        s.koedamLeft = 0
        XCTAssertEqual(s.entries.map { $0.sentence(for: .dfStar) }, ["Lobos parietais: sem atrofia posterior (escala de Koedam 0 bilateralmente)."])
        // Só um lado pontuado: a escala fica de fora até os dois terem nota.
        s.koedamLeft = nil
        XCTAssertTrue(s.entries.isEmpty)
        s.mtaRight = 2
        s.mtaLeft = 2
        XCTAssertEqual(s.entries.map(\.kind), [.mta])
        XCTAssertEqual(s.incomplete, ["Koedam"])
    }

    /// A ordem no texto é a das escalas, e cada uma tem o seu lugar: pontuar outra não apaga a primeira.
    func testScalesLiveSideBySideInTheReport() {
        var s = VisualScales()
        s.fazekasPeriventricular = 1
        s.fazekasDeep = 1
        s.gca = 0
        var book = ReportBook()
        for e in s.entries { book.record(e) }
        XCTAssertEqual(book.ordered.count, 2)
        XCTAssertEqual(book.text(for: .sabin).components(separatedBy: "\n").first,
                       "Focos hiperintensos em T2/FLAIR na substância branca dos hemisférios cerebrais (Fazekas periventricular 1 e profunda 1).")
        XCTAssertEqual(book.text(for: .dfStar).components(separatedBy: "\n").last, "Redução volumétrica encefálica: ausente (GCA 0).")
    }
}
