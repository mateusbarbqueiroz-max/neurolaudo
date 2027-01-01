import XCTest
@testable import NeuroLaudo

/// Exames de coluna em partes e a escolha entre séries do mesmo tipo. Os nomes, as faixas (em mm, para cima é a cabeça) e as espessuras são de
/// exames públicos e anônimos do acervo Imaging Data Commons.
final class ExamPartsTests: XCTestCase {
    private func s(_ uid: String, _ name: String, _ plane: ImagePlane? = nil, _ coverage: ClosedRange<Double>? = nil, images: Int = 25, number: Int? = nil,
                   mm: Double = 4, modality: String = "MR", frame: String = "1.2.3", is3D: Bool = false) -> SeriesInfo {
        var header = DicomHeader()
        header.sliceThicknessMM = mm
        header.isVolumetric = is3D
        header.frameOfReference = frame
        switch plane {
        case .axial: header.orientation = [1, 0, 0, 0, 1, 0]
        case .sagittal: header.orientation = [0, 1, 0, 0, 0, -1]
        case .coronal: header.orientation = [1, 0, 0, 0, 0, -1]
        case nil: break
        }
        return SeriesInfo(uid: uid, description: name, modality: modality, imageCount: images, seriesNumber: number, header: header, coverage: coverage)
    }

    /// As séries que abrem, por posição do protocolo.
    private func open(_ series: [SeriesInfo], _ proto: NeuroProtocol = NeuroProtocols.mrSpine) -> [String: String] {
        let selection = NeuroProtocols.select(proto, from: series)
        return Dictionary(uniqueKeysWithValues: zip(selection.labels, selection.series.map(\.uid)))
    }

    private func parts(_ series: [SeriesInfo]) -> [[String]] { NeuroProtocols.parts(NeuroProtocols.mrSpine, from: series).map { $0.series.map(\.uid) } }

    // MARK: entre séries do mesmo tipo

    /// A série de contar as vértebras tem o campo grande e poucos detalhes: a de leitura abre no lugar dela.
    func testCountingSeriesComesLast() {
        let series = [s("conta", "SAG T1 COUNTING", .sagittal, images: 17, number: 4), s("t1", "Sag T1 FSE", .sagittal, images: 15, number: 6)]
        XCTAssertEqual(open(series)["T1 sagital"], "t1")
        XCTAssertEqual(open([series[0]])["T1 sagital"], "conta", "sem outra, ela serve")
    }

    /// O T2 3D, de corte fino, serve para reconstruir; a leitura é no 2D.
    func testReadingThicknessInTheSpine() {
        let series = [s("cube", "Sag T2 CUBE", .sagittal, images: 176, number: 3, mm: 1), s("t2", "Sag T2 FRFSE", .sagittal, images: 15, number: 5, mm: 3),
                      s("vista", "AX T2 3D", .axial, images: 116, number: 7, mm: 1), s("ax", "AX T2", .axial, images: 36, number: 8, mm: 3)]
        XCTAssertEqual(open(series)["T2 sagital"], "t2")
        XCTAssertEqual(open(series)["T2 axial"], "ax")
        XCTAssertEqual(open([series[0], series[2]])["T2 sagital"], "cube")
    }

    /// Cervical de verdade, da GE: o CUBE sagital de 2 mm e a reformatação axial dele, que cobre mais coluna do que o axial adquirido.
    func testAcquiredSeriesBeforeTheReformatThatCoversMore() {
        func recon(_ uid: String, _ name: String) -> SeriesInfo {
            var one = s(uid, name, .axial, -190...30, images: 221, number: 350, mm: 1, is3D: true)
            one.header?.imageType = ["DERIVED", "SECONDARY", "REFORMATTED", "AVERAGE"]
            one.header?.repetitionTimeMS = 2000
            one.header?.echoTimeMS = 120
            return one
        }
        let sagittals = [s("cube", "T2 Sag Cube 3D  reform ax& obl", .sagittal, -196.6...37.7, images: 96, number: 3, mm: 2, is3D: true),
                         s("sag", "T2 Sag", .sagittal, -196.5...29.1, images: 17, number: 4, mm: 3), s("t1", "T1 Sag", .sagittal, -196.5...29.1, images: 17, number: 5, mm: 3)]
        let axial = [s("ax", "AX T2", .axial, -166.6 ... -36.7, images: 43, number: 7, mm: 3), s("ax1", "Ax T1 Pre", .axial, -166.6 ... -36.7, images: 43, number: 8, mm: 3)]
        XCTAssertEqual(SeriesClassifier.classify(recon("recon", "AX RECON")), .t2)
        let opened = open(sagittals + axial + [recon("recon", "AX RECON")])
        XCTAssertEqual(opened["T2 sagital"], "sag")
        XCTAssertEqual(opened["T2 axial"], "ax")
        XCTAssertEqual(opened["T1 axial"], "ax1")
        XCTAssertEqual(parts(sagittals + axial + [recon("recon", "AX RECON")]).count, 1)
        // Um bloco curto, de um disco só, não faz as vezes da coluna inteira.
        let short = [s("bloco", "AX T2", .axial, -60 ... -45, images: 5, number: 7, mm: 3)]
        XCTAssertEqual(open(sagittals + short + [recon("recon", "AX RECON")])["T2 axial"], "recon")
        XCTAssertEqual(open([sagittals[0], recon("recon", "AX RECON")]), ["T2 sagital": "cube", "T2 axial": "recon"], "sem outra, ela serve")
    }

    /// Entre aparelhos diferentes os nomes não batem: ao lado do corte de 5 mm vem um de leitura, e não a fina, que tem dez vezes mais imagens.
    func testThePriorSeriesHasTheSameKindOfSlice() {
        let now = s("hoje", "CRANIO S/C", .axial, images: 32, mm: 5, modality: "CT")
        let prior = [s("fina", "Head 0.625", .axial, images: 260, number: 2, mm: 0.625, modality: "CT"), s("grossa", "Head 4.0", .axial, images: 38, number: 3, mm: 4, modality: "CT")]
        XCTAssertEqual(PriorStudies.counterpart(of: now, in: prior)?.uid, "grossa")
        XCTAssertEqual(PriorStudies.counterpart(of: s("hoje", "CRANIO FINA", .axial, images: 300, mm: 0.5, modality: "CT"), in: prior)?.uid, "fina")
        XCTAssertEqual(PriorStudies.counterpart(of: now, in: [prior[0]])?.uid, "fina", "sem outra, ela serve")
        // Na coluna, a reformatação cobre um pouco mais do trecho do que a adquirida, e perde mesmo assim.
        let spine = [s("recon", "AX T2 CUBE RECON", .axial, -130...0, images: 200, number: 250, mm: 1, is3D: true), s("ax", "AX T2 FSE", .axial, -110...0, images: 33, number: 6, mm: 3)]
        let today = s("hoje", "T2_TSE_TRA", .axial, -130...0, images: 40, mm: 3)
        XCTAssertEqual(PriorStudies.counterpart(of: today, in: spine, covering: -130...0)?.uid, "ax")
        XCTAssertEqual(PriorStudies.counterpart(of: today, in: [spine[0], s("ax", "AX T2 FSE", .axial, -250 ... -125, images: 33, mm: 3)], covering: -130...0)?.uid, "recon",
                       "de outra altura, não serve")
    }

    func testPlainT1BeforeTheFatSuppressedOne() {
        XCTAssertEqual(open([s("fs", "SAG T1 FS", .sagittal, images: 20, number: 3), s("t1", "SAG T1", .sagittal, images: 15, number: 5)])["T1 sagital"], "t1")
    }

    /// A sequência repetida foi repetida porque a primeira saiu mexida. O T1 fica no primeiro: o segundo pode ser depois do contraste.
    func testRepeatedSequenceOpensTheLastOne() {
        let t2 = [s("a", "SAG T2", .sagittal, -100...100, images: 15, number: 3), s("b", "SAG T2", .sagittal, -100...100, images: 15, number: 4)]
        XCTAssertEqual(open(t2)["T2 sagital"], "b")
        let stopped = [t2[0], s("b", "SAG T2", .sagittal, -100...100, images: 6, number: 4)]
        XCTAssertEqual(open(stopped)["T2 sagital"], "a", "a repetição interrompida tem menos cortes")
        let t1 = [s("a", "SAG T1", .sagittal, -100...100, images: 15, number: 3), s("b", "SAG T1", .sagittal, -100...100, images: 15, number: 9)]
        XCTAssertEqual(open(t1)["T1 sagital"], "a")
        let other = [s("a", "SAG T2", .sagittal, images: 15, number: 3), s("b", "SAG T2 TSE", .sagittal, images: 15, number: 4)]
        XCTAssertEqual(open(other)["T2 sagital"], "a", "de nome diferente não é repetição")
    }

    /// Na cervical, o axial às vezes só existe em gradiente ou em sequência balanceada.
    func testAxialOfTheCervicalSpineWithoutT2() {
        let series = [s("sag", "SAG T2", .sagittal, number: 2), s("cosmic", "Ax 3D COSMIC", .axial, images: 60, number: 4, mm: 2)]
        XCTAssertEqual(open(series)["T2 axial"], "cosmic")
        XCTAssertFalse(NeuroProtocols.select(NeuroProtocols.mrSpine, from: series).missing.contains("T2 axial"))
        let both = series + [s("t2", "T2_TRA_Stack", .axial, images: 30, number: 6)]
        XCTAssertEqual(open(both)["T2 axial"], "t2")
        XCTAssertEqual(open(both)["T2* axial"], "cosmic")
    }

    /// Numa TC de pescoço e tórax, a janela de partes moles é do pescoço.
    func testNeckCTOpensTheNeck() {
        let series = [s("pulmao", "Lung_3_0_CE", .axial, images: 160, number: 3, mm: 3, modality: "CT"),
                      s("pescoco", "Neck_3_0_CE", .axial, images: 90, number: 5, mm: 3, modality: "CT")]
        XCTAssertEqual(open(series, NeuroProtocols.ctNeck)["partes moles axial"], "pescoco")
        let onlyAngio = [s("angio", "CTA NECK 3.0", .axial, images: 160, number: 3, mm: 3, modality: "CT")]
        XCTAssertEqual(open(onlyAngio, NeuroProtocols.ctNeck)["partes moles axial"], "angio")
    }

    /// Dizer a região no nome não passa na frente da espessura de leitura.
    func testThicknessStillDecidesTheHeadCT() {
        let series = [s("fino", "Head 1.0 H31s", .axial, images: 160, number: 2, mm: 1, modality: "CT"),
                      s("leitura", "AXIAL 5MM", .axial, images: 32, number: 3, mm: 5, modality: "CT")]
        XCTAssertEqual(open(series, NeuroProtocols.ctHead)["parênquima"], "leitura")
    }

    // MARK: partes

    /// Axial da lombar em dois blocos: abre o de cima, e o de baixo é a outra parte, com o mesmo sagital.
    func testTwoAxialBlocks() {
        let series = [s("sag", "SAG T2", .sagittal, -120...190, number: 2), s("t1", "SAG T1", .sagittal, -120...190, number: 3),
                      s("baixo", "AX T2 LOWER", .axial, -79...19, images: 22, number: 5), s("cima", "AX T2 UPPER", .axial, 11...153, images: 30, number: 6)]
        XCTAssertEqual(parts(series), [["sag", "t1", "cima"], ["sag", "t1", "baixo"]])
        XCTAssertEqual(NeuroProtocols.select(NeuroProtocols.mrSpine, from: series).series.map(\.uid), ["sag", "t1", "cima"])
    }

    /// Coluna toda: cada bloco axial com o sagital que o cobre.
    func testWholeSpineInThreeParts() {
        let series = [s("sagA", "SAGITTAL T2 UPPER MID", .sagittal, -421 ... -81, images: 14, number: 3),
                      s("sagB", "SAGITTAL T2 LOWER", .sagittal, -566 ... -244, images: 18, number: 4),
                      s("toracica", "AXIAL T2 UPPER THORACIC", .axial, -389 ... -131, images: 50, number: 7),
                      s("cervical", "AXIAL T2 CERVICAL", .axial, -142...73, images: 40, number: 6),
                      s("baixo", "AXIAL T2 LOWER", .axial, -516 ... -302, images: 40, number: 8)]
        XCTAssertEqual(parts(series), [["sagA", "cervical"], ["sagA", "toracica"], ["sagB", "baixo"]])
    }

    /// Um bloco pequeno, acrescentado no fim do exame, vem depois do principal, mesmo que fique acima dele.
    func testSmallBlockComesAfterTheMainOne() {
        XCTAssertEqual(parts([s("sag", "SAG T2", .sagittal, -120...190, number: 2), s("add", "Ax T2 add", .axial, -54 ... -13, images: 8, number: 9),
                              s("ax", "Ax T2 FRFSE", .axial, 24...169, images: 30, number: 5)]), [["sag", "ax"], ["sag", "add"]])
        XCTAssertEqual(parts([s("sag", "SAG T2", .sagittal, -544...27, number: 2), s("a", "AX T2 STACK", .axial, -513 ... -304, number: 5), s("b", "AX T2 STACK", .axial, -338 ... -180, number: 6),
                              s("c", "AX T2 THORACIC STACK", .axial, -80 ... -16, number: 7)]), [["sag", "b"], ["sag", "a"], ["sag", "c"]])
    }

    /// O T1 e o T1 pós-contraste acompanham o bloco do T2 que cobrem.
    func testEachT1GoesWithItsBlock() {
        let series = [s("sag", "SAG T2", .sagittal, -120...190, number: 2),
                      s("t2a", "AX T2 UPPER", .axial, 11...153, number: 5), s("t2b", "AX T2 LOWER", .axial, -79...19, number: 6),
                      s("t1b", "AX T1 LOWER", .axial, -79...19, number: 7), s("t1a", "AX T1 UPPER", .axial, 11...153, number: 8),
                      s("gdb", "AX T1 FS POST LOWER", .axial, -79...19, number: 12), s("gda", "AX T1 FS POST UPPER", .axial, 11...153, number: 13)]
        XCTAssertEqual(parts(series), [["sag", "t2a", "t1a", "gda"], ["sag", "t2b", "t1b", "gdb"]])
    }

    /// Dois blocos com metade em comum mostram o mesmo trecho: abre o que cobre mais, e o outro fica para depois.
    func testOverlappingBlocksAreOnePart() {
        let series = [s("sag", "SAG T2", .sagittal, -230...120, number: 2), s("baixo", "Lower Ax T2", .axial, -207 ... -45, images: 40, number: 4),
                      s("todo", "Ax T2 5thk/2sp", .axial, -198...89, images: 38, number: 5)]
        XCTAssertEqual(parts(series), [["sag", "todo"]])
        let discs = [s("discos", "FL:A/AX DISCS T2 FRFSE", .axial, -405 ... -228, number: 5), s("lwr", "FL:A/AX LWR STK T2 FRFSE", .axial, -423 ... -314, number: 6),
                     s("uppr", "FL:A/AX UPPR STK T2 FRFSE", .axial, -335 ... -221, number: 7)]
        XCTAssertEqual(parts(discs), [["discos"]])
        // O T1 mais comprido que o T2 também é do mesmo trecho.
        XCTAssertEqual(parts([s("t2", "AX T2", .axial, -30...106, number: 4), s("t1", "AX T1 BLOCK", .axial, -72...138, number: 5)]), [["t2", "t1"]])
    }

    /// Um trecho que só tem o axial com contraste, ou só o sagital, também é uma parte.
    func testPartsWithoutAnAxialT2() {
        let post = [s("sag", "SAG T2", .sagittal, -260...150, number: 2), s("t2", "T2 AX", .axial, -94...100, number: 4),
                    s("gd", "T1 AX FS POST", .axial, -178 ... -79, number: 8)]
        XCTAssertEqual(parts(post), [["sag", "t2"], ["sag", "gd"]])
        let stations = [s("t2", "SAG T2 T-SPINE", .sagittal, -303...17, number: 2), s("l", "SAG T1 +C  L/SPINE", .sagittal, -530 ... -229, number: 8),
                        s("c", "SAG T1 +C  C-SPINE", .sagittal, -71...170, number: 9)]
        XCTAssertEqual(parts(stations), [["c"], ["t2"], ["l"]])
        // Com o axial em um trecho só, é por ele que o exame abre.
        XCTAssertEqual(parts(stations + [s("t1", "AX T1 T-SPINE", .axial, -283...10, number: 5)]), [["t2", "t1"], ["c"], ["l"]])
    }

    /// Abre primeiro um trecho que tem o T2 axial.
    func testThePartWithTheAxialT2ComesFirst() {
        let series = [s("sag", "SAG T2", .sagittal, -293...27, number: 2), s("t2", "AX T2 THORACIC STACK", .axial, -80 ... -16, number: 4),
                      s("gdA", "AX T1 FS POST UPPER-LOWER", .axial, -130...35, number: 8), s("gdB", "AX T1 FS POST -LOWER", .axial, -269 ... -95, number: 9)]
        XCTAssertEqual(parts(series), [["sag", "t2", "gdA"], ["sag", "gdB"]])
    }

    /// Uma série de altura desconhecida só entra na primeira parte.
    func testUnknownCoverageGoesToTheFirstPart() {
        let series = [s("sag", "SAG T2", .sagittal, -170...133, number: 2), s("t2", "T2 AX", .axial, -94...100, number: 4),
                      s("mpr", "T2 AX MPR", .axial, number: 6), s("gd", "T1 AX FS POST", .axial, -178 ... -79, number: 8), s("t1", "T1 AX", .axial, number: 7)]
        XCTAssertEqual(parts(series), [["sag", "t2", "t1"], ["sag", "gd"]])
    }

    /// O que falta é o que nenhuma parte tem.
    func testMissingIsAboutTheWholeExam() {
        let series = [s("sag", "SAG T2", .sagittal, -544...27, number: 2), s("stir", "SAG STIR", .sagittal, -544 ... -200, number: 3),
                      s("a", "AX T2 UPPER", .axial, -150 ... -10, number: 5), s("b", "AX T2 LOWER", .axial, -400 ... -260, number: 6)]
        let parts = NeuroProtocols.parts(NeuroProtocols.mrSpine, from: series)
        XCTAssertEqual(parts.map(\.missing), [["T1 sagital"], ["T1 sagital"]])
        XCTAssertEqual(parts.map { $0.series.map(\.uid) }, [["sag", "a"], ["sag", "stir", "b"]])
    }

    /// Sem saber o que cada série cobre, ou com o paciente reposicionado entre o T2 e o contraste, não há como separar: é uma parte só.
    func testUnknownCoverageIsOnePart() {
        XCTAssertEqual(parts([s("sag", "SAG T2", .sagittal, number: 2), s("a", "AX T2 UPPER", .axial, number: 5), s("b", "AX T2 LOWER", .axial, number: 6)]),
                       [["sag", "a"]])
        XCTAssertEqual(parts([s("t2", "Ax T2 STACK TSPINE", .axial, -245 ... -121, number: 5, frame: "1.1"),
                              s("gd", "POST Ax T1 FS-DISC TSPIN", .axial, 239...374, number: 9, frame: "2.2")]), [["t2", "gd"]])
        XCTAssertEqual(parts([]), [[]])
    }

    /// Cervical e lombar em duas mesas: as coordenadas não se comparam, mas cada uma tem o seu T2 axial.
    func testTwoFramesOfReference() {
        let series = [s("cs", "SAG T2", .sagittal, -120...120, number: 2, frame: "1.1"), s("ca", "AX T2", .axial, -60...60, number: 3, frame: "1.1"),
                      s("ls", "SAG T2", .sagittal, -140...140, number: 7, frame: "2.2"), s("la", "AX T2", .axial, -80...70, number: 8, frame: "2.2")]
        XCTAssertEqual(parts(series), [["cs", "ca"], ["ls", "la"]])
    }

    /// O encéfalo não se divide.
    func testBrainIsOnePart() {
        let series = [s("a", "AX FLAIR", .axial, 0...140, number: 2), s("b", "AX T2", .axial, 0...140, number: 3), s("c", "AX T2 FOSSA", .axial, -60 ... -10, number: 4)]
        XCTAssertEqual(NeuroProtocols.parts(NeuroProtocols.mrBrain, from: series).count, 1)
    }
}
