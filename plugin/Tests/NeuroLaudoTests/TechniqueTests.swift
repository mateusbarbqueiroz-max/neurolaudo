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

    // MARK: contraste

    /// Muitos aparelhos deixam vazio o nome do contraste e preenchem a via, o ingrediente ou o volume.
    private func c(_ name: String, _ modality: String = "MR", agent: String? = nil, ingredient: String? = nil, route: String? = nil,
                   dose: Double? = nil, plane: ImagePlane = .axial) -> SeriesInfo {
        var made = s(name, modality, field: 1.5, agent: agent)
        made.header?.contrastIngredient = ingredient
        made.header?.contrastRoute = route
        made.header?.contrastDose = dose
        made.header?.orientation = plane == .axial ? [1, 0, 0, 0, 1, 0] : [1, 0, 0, 0, 0, -1]
        return made
    }

    private func contrast(_ study: String, _ series: [SeriesInfo]) -> Technique.Contrast? { Technique.facts(study: study, series: series)?.contrast }

    func testContrastFromTheOtherFieldsOfTheHeader() {
        let plain = [c("Sag T1"), c("Sag T2")]
        XCTAssertEqual(contrast("RM COLUNA", plain), .without)
        XCTAssertEqual(contrast("RM COLUNA", plain + [c("Sag T1", route: "IV")]), .beforeAndAfter)
        XCTAssertEqual(contrast("RM COLUNA", plain + [c("Sag T1", ingredient: "GADAVIST")]), .beforeAndAfter)
        XCTAssertEqual(contrast("RM COLUNA", [c("Sag T1", dose: 0), c("Sag T2", dose: 0)]), .without, "zero é o campo preenchido pelo aparelho")
        XCTAssertEqual(contrast("TC PESCOCO", [c("PARTES MOLES", "CT", route: "IV")]), .after)
        XCTAssertEqual(contrast("TC PESCOCO", [c("PARTES MOLES", "CT", dose: 95)]), .after)
        XCTAssertEqual(contrast("TC PESCOCO", [c("PARTES MOLES", "CT", route: "Oral & IV")]), .after)
        XCTAssertEqual(contrast("TC PESCOCO", [c("PARTES MOLES", "CT", agent: "BARIO", route: "Oral")]), .without, "a frase é da injeção na veia")
    }

    /// A subtração, a perfusão e o T2* depois do gadolínio também dizem que houve contraste, embora não sejam um T1.
    func testContrastFromTheNameOfAnySeries() {
        XCTAssertEqual(contrast("RM ENCEFALO", [c("AX FLAIR"), c("axial t1 mprage post gad SUB")]), .beforeAndAfter)
        XCTAssertEqual(contrast("RM ENCEFALO", [c("AX FLAIR"), c("Gad Ax GRE EPI")]), .beforeAndAfter)
        XCTAssertEqual(contrast("RM ENCEFALO", [c("AX FLAIR"), c("ep2d_perf")]), .unknown, "pode ter sido com ou sem injeção")
        XCTAssertEqual(contrast("RM ENCEFALO COM CONTRASTE", [c("AX FLAIR"), c("ep2d_perf")]), .beforeAndAfter)
        XCTAssertEqual(contrast("RM ENCEFALO", [c("AX FLAIR"), c("3D ASL"), c("pCASL CBF")]), .without, "o ASL não usa contraste")
        XCTAssertEqual(contrast("RM ENCEFALO", [c("SAG T1"), c("AX T2 FOSSA POST"), c("AX T2 POS OP")]), .without)
        XCTAssertEqual(contrast("ANGIO RM CERVICAL", [c("Ax 3D TRICKS")]), .beforeAndAfter, "não existe sem contraste")
    }

    /// Só um "POST" em uma série que não é T1, contra o nome do exame: a palavra também é usada para outras coisas.
    func testPostAloneAgainstTheNameOfTheExam() throws {
        let series = [c("SAG T1"), c("T2Post1"), c("T2Post2")]
        XCTAssertEqual(contrast("MRI HEAD", series), .beforeAndAfter)
        let facts = try XCTUnwrap(Technique.facts(study: "MRI HEAD WITHOUT CON", series: series))
        XCTAssertEqual(facts.contrast, .unknown)
        XCTAssertEqual(facts.doubt, "Confira o contraste: o nome do exame diz que não houve, e o de uma série diz que houve.")
        // O contraste decidido na hora: o pedido era sem, e há um T1 de depois ou uma série que cita o gadolínio.
        XCTAssertEqual(contrast("RM CRANIO SEM CONTRASTE", [c("SAG T1"), c("SAG T1 POS")]), .beforeAndAfter)
        XCTAssertEqual(contrast("RM CRANIO SEM CONTRASTE", [c("SAG T1"), c("AX FLAIR GD")]), .beforeAndAfter)
    }

    /// O nome do exame diz que houve contraste, e nada nas séries mostra isso: quem lauda decide.
    func testDoubtAboutTheContrastLeavesTheBlank() throws {
        let plain = [c("t1_tse_sag"), c("t2_tse_sag")]
        let facts = try XCTUnwrap(Technique.facts(study: "RM COLUNA LOMBAR COM CONTRASTE", series: plain))
        XCTAssertEqual(facts.contrast, .unknown)
        XCTAssertEqual(facts.styled[.dfStar], "Aquisição em aparelho de ressonância de 1,5 T, ___ injeção intravenosa de meio de contraste paramagnético.")
        XCTAssertEqual(facts.doubt, "Confira o contraste: o nome do exame diz que houve, e nenhuma série mostra isso.")
        for name in ["RM CRANIO C/ CONTRASTE", "RM CRANIO COM E SEM CONTRASTE", "RM CRANIO SEM E COM CONTRASTE", "RM CRANIO CONTRASTADA", "RM CRANIO C/C",
                     "MRI BRAIN W CONTRAST", "MRI BRAIN W/WO", "MR_SPINE_W_WO_CONTRAST", "MRI BRAIN WITH AND WITHOUT CONTRAST", "MRI BRAIN W & W/O",
                     "MRI Hd wow", "RM CRANIO COM/SEM CONTRASTE", "RM CRANIO C/ E S/ CONTRASTE", "RM CRANIO S/ E C/ CONTRASTE", "MRI BRAIN W/IV CONTRAST",
                     "MR NECK SOFT TISSUE W", "RM CRANIO CE", "MRI IAMS post Gad"] {
            XCTAssertEqual(contrast(name, plain), .unknown, name)
        }
        for name in ["RM CRANIO", "RM CRANIO SEM CONTRASTE", "RM CRANIO S/ CONTRASTE", "RM CRANIO SEM CONTRASTE COM SEDACAO", "MRI BRAIN WO CONTRAST",
                     "MRI BRAIN W/O CONTRAST", "MR HEAD WITHOUT CON", "MRI C SPINE W O CON", "RM COLUNA C E T", "RM DE CRANIO COM SEDACAO", "MRI C AND T SPINE"] {
            XCTAssertEqual(contrast(name, plain), .without, name)
        }
        XCTAssertNil(Technique.facts(study: "RM CRANIO", series: plain)?.doubt)
        XCTAssertEqual(try text("TC PESCOCO COM CONTRASTE", [c("PARTES MOLES", "CT")])[.sabin],
                       "Técnica: Aquisição volumétrica em equipamento de múltiplos detectores, com reconstruções multiplanares. Contraste: ___.")
    }

    /// O contrário: só a via está preenchida, e o exame se diz sem contraste. Com o nome do contraste no cabeçalho não há dúvida.
    func testOnlyTheRouteAgainstTheNameOfTheExam() throws {
        let facts = try XCTUnwrap(Technique.facts(study: "RM CRANIO SEM CONTRASTE", series: [c("SAG T1", route: "IV"), c("AX FLAIR", route: "IV")]))
        XCTAssertEqual(facts.contrast, .unknown)
        XCTAssertEqual(facts.doubt, "Confira o contraste: o nome do exame diz que não houve, e o aparelho registrou injeção na veia.")
        XCTAssertEqual(contrast("RM CRANIO SEM CONTRASTE", [c("SAG T1"), c("SAG T1", agent: "GADOVIST")]), .beforeAndAfter)
    }

    /// O MIP de uma TC sem contraste não é uma angio.
    func testMIPOfAPlainCT() {
        XCTAssertEqual(contrast("TC PESCOCO E TORAX", [c("PARTES MOLES", "CT"), c("AX MIP 8x5", "CT")]), .without)
        XCTAssertEqual(contrast("ANGIO TC CRANIO", [c("AX 0.6", "CT"), c("MIP AX", "CT")]), .after, "não há angio-TC sem contraste")
        XCTAssertEqual(contrast("TC PESCOCO E TORAX", [c("PARTES MOLES", "CT"), c("Body Sag-MIP 3.0 CE", "CT")]), .beforeAndAfter)
        // No crânio, o MIP é quase sempre de uma angio.
        let head = Technique.facts(study: "TC CRANIO", series: [c("AX 0.6", "CT"), c("MIP AX", "CT")])
        XCTAssertEqual(head?.contrast, .unknown)
        XCTAssertEqual(head?.doubt, "Confira o contraste: há um MIP, e nada diz se houve injeção.")
        XCTAssertEqual(contrast("TC CRANIO", [c("AX 0.6", "CT"), c("PULMAO", "CT"), c("MIP TORAX", "CT")]), .without)
    }

    /// A fase no nome da série já diz que houve contraste.
    func testPhasesOfContrastInCT() {
        for name in ["Venous Phase 5.0 B20f", "PESCOCO FASE VENOSA", "Renal Delays 5.0", "FASE TARDIA", "PORTAL 1.25MM", "EQUILIBRIO", "Excretor Phase 5.0"] {
            XCTAssertEqual(contrast("TC PESCOCO", [c(name, "CT")]), .after, name)
        }
    }

    /// As reformatações às vezes vêm sem os campos do contraste: só uma série axial conta como a fase de antes.
    func testReformatsAreNotAPhaseBeforeContrast() {
        let after = c("PARTES MOLES", "CT", route: "IV")
        XCTAssertEqual(contrast("TC PESCOCO", [after, c("COR", "CT", plane: .coronal)]), .after)
        XCTAssertEqual(contrast("TC PESCOCO", [after, c("AX 5.0", "CT")]), .beforeAndAfter)
        XCTAssertEqual(contrast("TC PESCOCO", [c("A_P_W_IV_5_0", "CT"), c("PESCOCO COM IV", "CT"), c("Renal_Delays", "CT")]), .after)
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
        XCTAssertEqual(name("RM COL CERV", "MR"), "Ressonância magnética da coluna cervical")
        XCTAssertEqual(name("RM COLUNA DORSO LOMBAR", "MR"), "Ressonância magnética da coluna torácica e lombar")
        XCTAssertEqual(name("RM COLUNA TORACOLOMBAR", "MR"), "Ressonância magnética da coluna torácica e lombar")
        XCTAssertEqual(name("TC COLUNA LS", "CT"), "Tomografia computadorizada da coluna lombossacra")
        XCTAssertEqual(name("RM TRANSICAO CRANIOCERVICAL", "MR"), "Ressonância magnética da transição craniocervical")
        XCTAssertEqual(name("TC SEIOS DA FACE", "CT"), "Tomografia computadorizada dos seios da face")
        XCTAssertEqual(name("ANGIO RM ARTERIAL CEREBRAL", "MR"), "Angiorressonância magnética arterial")
        XCTAssertEqual(name("ANGIO-TC DE CRANIO E PESCOCO", "CT"), "Angiotomografia computadorizada")
        XCTAssertEqual(name("RM ENCEFALO E COLUNA CERVICAL", "MR"), "Ressonância magnética do encéfalo e da coluna cervical")
        XCTAssertEqual(name("TC CRANIO + ANGIO TC DE CRANIO", "CT"), "Tomografia computadorizada do crânio e angiotomografia computadorizada")
        XCTAssertEqual(name("", "MR"), "Ressonância magnética")
        XCTAssertEqual(name("RM JOELHO", "MR"), "Ressonância magnética")
        // Os nomes da tabela TUSS dizem o que pode ter sido feito, e não o que foi: o primeiro vale, e o nível da coluna fica de fora.
        XCTAssertEqual(name("TC - Crânio ou sela túrcica ou órbitas", "CT"), "Tomografia computadorizada do crânio")
        XCTAssertEqual(name("RM - Coluna cervical ou dorsal ou lombar", "MR"), "Ressonância magnética da coluna")
        XCTAssertEqual(name("RM - Crânio (encéfalo)", "MR"), "Ressonância magnética do encéfalo")
        XCTAssertEqual(name("RM NEUROEIXO", "MR"), "Ressonância magnética do encéfalo e da coluna")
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

    /// Cervical, torácica e lombar do mesmo paciente são três laudos: uma não é o exame anterior da outra.
    func testPriorMustBeOfTheSameLevelOfTheSpine() {
        let lumbar = study("lombar", 100, ["MR"], "RM COLUNA LOMBO-SACRA")
        let cervical = study("cervical", 90, ["MR"], "RM COLUNA CERVICAL"), thoracic = study("toracica", 95, ["MR"], "RM DA COLUNA TORÁCICA")
        XCTAssertNil(PriorStudies.previous(of: lumbar, among: [cervical, thoracic]))
        XCTAssertNil(PriorStudies.mentioned(for: lumbar, among: [cervical, thoracic]))
        XCTAssertNil(PriorStudies.sides(front: cervical, among: [lumbar, cervical], reading: ["lombar"]), "o link da cervical não vira par da lombar")
        XCTAssertEqual(PriorStudies.previous(of: lumbar, among: [study("l", 5, ["MR"], "RM COLUNA LOMBAR"), cervical])?.uid, "l")
        XCTAssertEqual(PriorStudies.previous(of: lumbar, among: [study("tl", 5, ["MR"], "RM COLUNA TORACO-LOMBAR"), cervical])?.uid, "tl")
        XCTAssertEqual(PriorStudies.previous(of: lumbar, among: [study("total", 5, ["MR"], "RM COLUNA TOTAL")])?.uid, "total", "sem nível no nome, vale")
        XCTAssertEqual(PriorStudies.previous(of: study("ec", 100, ["MR"], "RM ENCEFALO E COLUNA CERVICAL"), among: [study("e", 5, ["MR"], "RM ENCEFALO"),
                                                                                                                     study("l", 50, ["MR"], "RM COLUNA LOMBAR")])?.uid, "e")
    }

    /// Angio arterial e venosa, do crânio e do pescoço: cada uma com a sua.
    func testPriorAngioMustShowTheSameVessels() {
        let venous = study("v", 100, ["MR"], "ANGIO RM VENOSA DE CRANIO")
        XCTAssertNil(PriorStudies.previous(of: venous, among: [study("a", 90, ["MR"], "ANGIO RM ARTERIAL DE CRANIO"), study("b", 91, ["MR"], "ANGIO-RM INTRACRANIANA")]),
                     "sem dizer a fase, a angio é arterial")
        XCTAssertEqual(PriorStudies.previous(of: venous, among: [study("v0", 5, ["MR"], "ANGIORRESSONÂNCIA VENOSA INTRACRANIANA")])?.uid, "v0")
        XCTAssertEqual(PriorStudies.previous(of: venous, among: [study("av", 5, ["MR"], "ANGIO RM ARTERIAL E VENOSA DE CRANIO")])?.uid, "av")
        let neck = study("p", 100, ["CT"], "ANGIO TC DE CAROTIDAS E VERTEBRAIS")
        XCTAssertNil(PriorStudies.previous(of: neck, among: [study("c", 90, ["CT"], "ANGIO TC ARTERIAL INTRACRANIANA")]))
        XCTAssertEqual(PriorStudies.previous(of: neck, among: [study("cp", 5, ["CT"], "ANGIO TC DE CRANIO E PESCOCO")])?.uid, "cp")
        XCTAssertEqual(PriorStudies.previous(of: neck, among: [study("t", 5, ["CT"], "ANGIO TC ARTERIAL")])?.uid, "t", "sem território no nome, vale")
    }

    /// O último exame do paciente pode ser de outra parte do corpo: não é o anterior do encéfalo.
    func testPriorIsNotOfTheRestOfTheBody() {
        let now = study("now", 100, ["CT"], "TC CRANIO")
        let body = ["TC TORAX", "TC ABDOME TOTAL", "ANGIO TC DE ARTERIAS PULMONARES", "TC DE QUADRIL"].enumerated().map { study("c\($0)", 90, ["CT"], $1) }
        XCTAssertNil(PriorStudies.previous(of: now, among: body))
        XCTAssertNil(PriorStudies.mentioned(for: now, among: body))
        XCTAssertEqual(PriorStudies.previous(of: now, among: body + [study("total", 5, ["CT"], "TC CRANIO, TORAX E ABDOME")])?.uid, "total")
        XCTAssertNil(PriorStudies.previous(of: study("angio", 100, ["CT"], "ANGIO TC INTRACRANIANA"), among: body))
        XCTAssertEqual(PriorStudies.previous(of: study("t", 100, ["CT"], "TC DE TORAX"), among: body)?.uid, "c0", "tórax com tórax")
    }

    /// Sem e com contraste, com dois números de acesso: é a mesma sessão. A TC de controle, horas depois, tem anterior.
    func testTheSameSessionIsNotAPrior() {
        let now = study("now", 100, ["CT"], "TC CRANIO COM CONTRASTE"), minute = 1.0 / 1_440
        let without = study("sem", 100 - 20 * minute, ["CT"], "TC CRANIO"), morning = study("manha", 100 - 300 * minute, ["CT"], "TC CRANIO")
        XCTAssertNil(PriorStudies.previous(of: now, among: [without]))
        XCTAssertNil(PriorStudies.sides(front: without, among: [now, without], reading: ["now"]))
        XCTAssertEqual(PriorStudies.previous(of: now, among: [without, morning])?.uid, "manha")
    }

    /// Os outros exames do paciente que ainda pedem laudo, quando um deles é concluído.
    func testExamsStillToBeReported() {
        let minute = 1.0 / 1_440, noon = 100.5, now = study("now", noon, ["MR"], "RM ENCEFALO")
        func left(_ others: StudyInfo...) -> [String] { PriorStudies.pending(besides: now, among: others + [now]).map(\.uid) }
        XCTAssertEqual(left(study("cervical", noon + 30 * minute, ["MR"], "RM COLUNA CERVICAL"), study("angio", noon - 30 * minute, ["MR"], "ANGIO RM ARTERIAL"),
                            study("tc", noon - 200 * minute, ["CT"], "TC CRANIO")), ["cervical", "angio", "tc"], "do mesmo dia, outra parte ou modalidade")
        XCTAssertEqual(left(study("perfusao", noon - 10 * minute, ["MR"], "RM ENCEFALO PERFUSAO")), ["perfusao"], "da mesma sessão")
        XCTAssertEqual(left(study("cedo", noon - 400 * minute, ["MR"], "RM ENCEFALO")), [], "o de horas antes é o anterior")
        XCTAssertEqual(left(study("antigo", 5, ["MR"], "RM ENCEFALO"), study("outro", 6, ["MR"], "RM COLUNA CERVICAL")), [], "os antigos vieram para consulta")
        XCTAssertEqual(left(study("novo", 130, ["MR"], "RM ENCEFALO")), ["novo"], "o mais novo ainda não foi laudado")
        XCTAssertEqual(left(StudyInfo(uid: "sem data", date: nil, modalities: ["MR"], description: "RM ENCEFALO")), [])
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
