import XCTest
@testable import NeuroLaudo

final class TechniqueTests: XCTestCase {
    private func s(_ description: String, _ modality: String = "MR", field: Double? = nil, agent: String? = nil,
                   images: Int = 25) -> SeriesInfo {
        var header = DicomHeader()
        header.magneticFieldT = field
        header.contrastAgent = agent
        return SeriesInfo(uid: description, description: description, modality: modality, imageCount: images, seriesNumber: nil, header: header)
    }

    private func text(_ study: String, _ series: [SeriesInfo]) throws -> [ClinicStyle: String] {
        try XCTUnwrap(Technique.facts(study: study, series: series)).styled
    }

    func testBrainMR() throws {
        let plain = [s("localizer", field: 3, images: 3), s("t1_mprage_sag", field: 3), s("t2_tse_tra", field: 3),
                     s("t2_tirm_tra_dark-fluid", field: 3), s("ep2d_diff_TRACEW", field: 3), s("ep2d_diff_ADC", field: 3), s("SWI_Images", field: 3)]
        var t = try text("RM ENCEFALO", plain)
        XCTAssertEqual(t[.dfStar], "Aquisição em aparelho de ressonância de 3,0 T, sem injeção intravenosa de meio de contraste paramagnético.")
        XCTAssertEqual(t[.sabin], "Técnica: Sequências multiplanares ponderadas em T1, T2, FLAIR, difusão e SWI.")
        t = try text("RM ENCEFALO", plain + [s("t1_mprage_sag_GD", field: 3, agent: "GADOLINIO")])
        XCTAssertEqual(t[.dfStar], "Aquisição em aparelho de ressonância de 3,0 T, antes e após injeção intravenosa de meio de contraste paramagnético.")
        XCTAssertEqual(t[.sabin], "Técnica: Sequências multiplanares ponderadas em T1, T2, FLAIR, difusão, SWI e T1 pós-gadolínio.")
    }

    func testSpineAndSellaMR() throws {
        XCTAssertEqual(try text("RM COLUNA LOMBAR", [s("t2_tse_sag", field: 1.494), s("t1_tse_sag", field: 1.494), s("t2_tirm_sag", field: 1.494)]),
                       [.dfStar: "Aquisição em aparelho de ressonância de 1,5 T, sem injeção intravenosa de meio de contraste paramagnético.",
                        .sabin: "Técnica: Sequências multiplanares ponderadas em T1, T2 e T2-FS/STIR."])
        let sella = [s("t1_tse_cor"), s("t2_tse_cor"), s("t1_tse_cor_dinamico", agent: "GD"), s("t1_tse_cor_GD", agent: "GD")]
        XCTAssertEqual(try text("RM SELA TURCICA", sella)[.sabin],
                       "Técnica: Sequências multiplanares ponderadas em T1, T2 e T1 pós-gadolínio com sequência dinâmica.")
    }

    /// Sem o campo no cabeçalho, fica a lacuna da máscara para quem lauda preencher.
    func testUnknownFieldLeavesTheBlank() throws {
        XCTAssertEqual(try text("RM ENCEFALO", [s("AX FLAIR")])[.dfStar],
                       "Aquisição em aparelho de ressonância de ___ T, sem injeção intravenosa de meio de contraste paramagnético.")
    }

    func testAngioMR() throws {
        XCTAssertEqual(try text("ANGIO RM ARTERIAL CEREBRAL", [s("TOF_3D_multi-slab"), s("TOF_3D_MIP_COR")])[.sabin],
                       "Técnica: Sequência 3D TOF com reconstruções multiplanares e tridimensionais.")
        XCTAssertEqual(try text("ANGIO RM CERVICAL", [s("Ax 3D TRICKS", agent: "GD")])[.sabin],
                       "Técnica: Sequência 3D TWIST/TRICKS pós-gadolínio com reconstruções multiplanares e tridimensionais.")
        XCTAssertEqual(try text("ANGIO RM CERVICAL E CEREBRAL", [s("TOF 3D"), s("t1_twist_tra", agent: "GD")])[.sabin],
                       "Técnica: Sequências 3D TOF e 3D TWIST/TRICKS pós-gadolínio com reconstruções multiplanares e tridimensionais.")
        // Encéfalo e angio no mesmo pedido: as sequências do encéfalo e a da angio.
        XCTAssertEqual(try text("RM DE ENCEFALO + ANGIO RM ARTERIAL", [s("AX FLAIR"), s("AX T2"), s("SAG T1"), s("TOF 3D")])[.sabin],
                       "Técnica: Sequências multiplanares ponderadas em T1, T2 e FLAIR. Sequência 3D TOF com reconstruções multiplanares e tridimensionais.")
    }

    func testCT() throws {
        XCTAssertEqual(try text("TC CRANIO", [s("Cranio 5.0 H31s", "CT"), s("Cranio 1.0 H60s", "CT"), s("Patient Protocol", "CT", images: 1)]),
                       [.dfStar: "Aquisição volumétrica em tomógrafo multidetectores, sem injeção intravenosa de meio de contraste iodado não-iônico.",
                        .sabin: "Técnica: Aquisição volumétrica em equipamento de múltiplos detectores, com reconstruções multiplanares. Contraste: Não utilizado."])
        let both = [s("AX SEM CONTRASTE", "CT"), s("AX POS CONTRASTE", "CT", agent: "IOVERSOL")]
        XCTAssertEqual(try text("TC CRANIO", both)[.dfStar],
                       "Aquisição volumétrica em tomógrafo multidetectores, antes e após injeção intravenosa de meio de contraste iodado não-iônico.")
        XCTAssertEqual(try text("TC PESCOCO", [s("AX PARTES MOLES", "CT", agent: "IOVERSOL")])[.dfStar],
                       "Aquisição volumétrica em tomógrafo multidetectores, após injeção intravenosa de meio de contraste iodado não-iônico.")
        XCTAssertEqual(try text("ANGIO TC ARTERIAL", [s("ANGIO 0.6", "CT"), s("MIP COR", "CT")])[.sabin],
                       "Técnica: Aquisição volumétrica em equipamento de múltiplos detectores, com reconstruções 3D e multiplanares. Contraste: IV não iônico.")
        XCTAssertEqual(try text("TC CRANIO AVC", [s("AX SEM", "CT"), s("ANGIO 0.6", "CT"), s("PERFUSAO 5.0", "CT")])[.sabin],
                       "Técnica: Aquisição volumétrica em equipamento de múltiplos detectores, com reconstruções 3D e multiplanares e mapas de perfusão CBF, CBV, MTT e TTD. Contraste: IV não iônico.")
    }

    func testNothingForOtherModalities() {
        XCTAssertNil(Technique.facts(study: "US CAROTIDAS", series: [s("x", "US")]))
        XCTAssertNil(Technique.facts(study: "RM", series: []))
    }
}

final class PriorExamTests: XCTestCase {
    private func study(_ uid: String, _ day: Double, _ modalities: [String], _ description: String?) -> StudyInfo {
        StudyInfo(uid: uid, date: Date(timeIntervalSince1970: 1_754_784_000 + day * 86_400), modalities: modalities, description: description)
    }

    func testExamNames() {
        func name(_ d: String, _ m: String) -> String { ExamName.text(description: d, modalities: [m]) }
        XCTAssertEqual(name("RM ENCEFALO", "MR"), "Ressonância magnética do encéfalo")
        XCTAssertEqual(name("TC CRANIO", "CT"), "Tomografia computadorizada do crânio")
        XCTAssertEqual(name("RM COLUNA LOMBO-SACRA", "MR"), "Ressonância magnética da coluna lombossacra")
        XCTAssertEqual(name("RM COLUNA CERVICAL", "MR"), "Ressonância magnética da coluna cervical")
        XCTAssertEqual(name("TC SEIOS DA FACE", "CT"), "Tomografia computadorizada dos seios da face")
        XCTAssertEqual(name("ANGIO RM ARTERIAL CEREBRAL", "MR"), "Angiorressonância magnética arterial")
        XCTAssertEqual(name("ANGIO-TC DE CRANIO E PESCOCO", "CT"), "Angiotomografia computadorizada")
        XCTAssertEqual(name("RM ENCEFALO E COLUNA CERVICAL", "MR"), "Ressonância magnética do encéfalo e da coluna cervical")
        XCTAssertEqual(name("TC CRANIO + ANGIO TC DE CRANIO", "CT"), "Tomografia computadorizada do crânio e angiotomografia computadorizada")
        XCTAssertEqual(name("", "MR"), "Ressonância magnética")
        XCTAssertEqual(name("RM JOELHO", "MR"), "Ressonância magnética")
    }

    func testComparisonLines() {
        let prior = study("p", 0, ["MR"], "ANGIO RM ARTERIAL CEREBRAL")
        XCTAssertEqual(PriorStudies.line(prior), [.dfStar: "Angiorressonância magnética arterial do dia 10/08/2025.",
                                                  .sabin: "Exame comparativo: Angiorressonância magnética arterial de 10/08/2025."])
        XCTAssertEqual(PriorStudies.line(nil), [.dfStar: "Imagens DICOM de exames anteriores indisponíveis.",
                                                .sabin: "Exame comparativo: Não disponível."])
    }

    /// O exame anterior é o da mesma região: a coluna do mês passado não serve para o encéfalo de hoje.
    func testPriorMustBeOfTheSameRegion() {
        let now = study("now", 100, ["MR"], "RM ENCEFALO")
        let spine = study("spine", 90, ["MR"], "RM COLUNA LOMBAR")
        let brain = study("brain", 10, ["MR"], "RM DE CRANIO COM CONTRASTE")
        let ct = study("ct", 95, ["CT"], "TC CRANIO")
        XCTAssertEqual(PriorStudies.previous(of: now, among: [now, spine, brain, ct])?.uid, "brain")
        XCTAssertNil(PriorStudies.previous(of: now, among: [now, spine]))
        // Exame sem nome reconhecível: a região não decide nada.
        XCTAssertEqual(PriorStudies.previous(of: now, among: [study("x", 5, ["MR"], "MR")])?.uid, "x")
        // Encéfalo com coluna serve para o encéfalo.
        let both = study("both", 50, ["MR"], "RM ENCEFALO E COLUNA CERVICAL")
        XCTAssertEqual(PriorStudies.previous(of: now, among: [spine, both, brain])?.uid, "both")
    }

    /// Para a linha de exame anterior vale também outra modalidade da mesma região, se não houver da mesma.
    func testPriorForTheTextAcceptsAnotherModality() {
        let now = study("now", 100, ["MR"], "RM ENCEFALO")
        let ct = study("ct", 95, ["CT"], "TC CRANIO")
        XCTAssertEqual(PriorStudies.mentioned(for: now, among: [now, ct])?.uid, "ct")
        XCTAssertEqual(PriorStudies.mentioned(for: now, among: [ct, study("mr", 5, ["MR"], "RM ENCEFALO")])?.uid, "mr")
        XCTAssertNil(PriorStudies.mentioned(for: now, among: [study("s", 5, ["CT"], "TC COLUNA LOMBAR")]))
    }

    func testCounterpartPrefersSamePlaneFromHeader() {
        func s(_ uid: String, _ d: String, _ o: [Double]) -> SeriesInfo {
            var h = DicomHeader()
            h.orientation = o
            return SeriesInfo(uid: uid, description: d, modality: "MR", imageCount: 25, seriesNumber: nil, header: h)
        }
        let axial: [Double] = [1, 0, 0, 0, 1, 0], coronal: [Double] = [1, 0, 0, 0, 0, -1]
        let prior = [s("cor", "FLAIR", coronal), s("ax", "FLAIR LONGO", axial)]
        // "FLAIR" tem o mesmo nome, mas é coronal: o corte equivalente é o axial.
        XCTAssertEqual(PriorStudies.counterpart(of: s("now", "FLAIR", axial), in: prior)?.uid, "ax")
    }
}
