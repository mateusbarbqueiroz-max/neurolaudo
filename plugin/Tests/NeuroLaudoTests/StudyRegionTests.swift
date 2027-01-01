import XCTest
@testable import NeuroLaudo

final class StudyRegionTests: XCTestCase {
    private func regions(_ description: String) -> [StudyRegion] { StudyRegion.found(in: description) }

    func testSingleRegions() {
        XCTAssertEqual(regions("RM ENCEFALO"), [.brain])
        XCTAssertEqual(regions("TC CRÂNIO SEM CONTRASTE"), [.brain])
        XCTAssertEqual(regions("TOMOGRAFIA COMPUTADORIZADA CRANIOENCEFÁLICA"), [.brain])
        XCTAssertEqual(regions("MRI BRAIN W/WO"), [.brain])
        XCTAssertEqual(regions("RM COLUNA LOMBAR"), [.spine])
        XCTAssertEqual(regions("RESSONÂNCIA MAGNÉTICA DA COLUNA LOMBOSSACRA"), [.spine])
        XCTAssertEqual(regions("RM CERVICAL"), [.spine])
        XCTAssertEqual(regions("TC COLUNA LOMBO-SACRA"), [.spine])
        XCTAssertEqual(regions("RM SELA TÚRCICA / HIPÓFISE"), [.sella])
        XCTAssertEqual(regions("TC SEIOS DA FACE"), [.face])
        XCTAssertEqual(regions("TC MASTOIDES/OSSOS TEMPORAIS/ORELHAS"), [.ears])
        XCTAssertEqual(regions("RM DOS OUVIDOS"), [.ears])
        XCTAssertEqual(regions("RM ÓRBITAS"), [.orbits])
        XCTAssertEqual(regions("TC DE PESCOÇO COM CONTRASTE"), [.neck])
        XCTAssertEqual(regions("RM JOELHO DIREITO"), [])
        XCTAssertEqual(regions(""), [])
    }

    /// Numa angio, "cerebral", "cervical" e "do crânio" dizem o território, não outro exame.
    func testAngio() {
        XCTAssertEqual(regions("ANGIO RM ARTERIAL CEREBRAL"), [.vessels])
        XCTAssertEqual(regions("ANGIORRESSONÂNCIA MAGNÉTICA VENOSA DO CRÂNIO"), [.vessels])
        XCTAssertEqual(regions("ANGIO TC ARTERIAL CERVICAL E INTRACRANIANA"), [.vessels])
        XCTAssertEqual(regions("ANGIO-TC DE CRANIO E PESCOCO"), [.vessels])
        XCTAssertEqual(regions("ANGIO-RM ARTERIAL E VENOSA DE CRANIO"), [.vessels])
    }

    func testCombinedExams() {
        XCTAssertEqual(regions("TC DE CRANIO + ANGIO TC DE CRANIO E PESCOCO"), [.brain, .vessels])
        XCTAssertEqual(regions("ANGIO RM ARTERIAL E RM DE ENCEFALO"), [.vessels, .brain])
        XCTAssertEqual(regions("RM ENCEFALO E COLUNA CERVICAL"), [.brain, .spine])
        XCTAssertEqual(regions("RM ENCÉFALO, ÓRBITAS, COLUNA CERVICAL, TORÁCICA E LOMBOSSACRA"), [.brain, .orbits, .spine])
        XCTAssertEqual(regions("RM FACE E PESCOCO"), [.face, .neck])
    }

    /// Os nomes da tabela TUSS, que muitos sistemas de hospital usam: um nome serve para vários exames.
    func testNamesOfTheBrazilianTable() {
        XCTAssertEqual(regions("TC - Crânio ou sela túrcica ou órbitas"), [.brain, .sella, .orbits])
        XCTAssertEqual(regions("TC - Mastóides ou orelhas"), [.ears])
        XCTAssertEqual(regions("TC - Face ou seios da face"), [.face])
        XCTAssertEqual(regions("TC - Coluna cervical ou dorsal ou lombar (até 3 segmentos)"), [.spine])
        XCTAssertEqual(regions("RM - Crânio (encéfalo)"), [.brain])
        XCTAssertEqual(regions("RM - Pescoço (nasofaringe, orofaringe, laringe, traquéia, tireóide, paratireóide)"), [.neck])
        XCTAssertEqual(regions("Espectroscopia por RM"), [.brain])
        XCTAssertEqual(regions("RM - Fluxo liquórico (como complementar)"), [.brain])
        XCTAssertEqual(regions("Angio-RM venosa de crânio"), [.vessels])
        for name in ["RM - Tórax (mediastino, pulmão, parede torácica)", "RM PAREDE TORACICA", "TC AORTA TORACICA", "RM - Articular (por articulação)",
                     "RM - Plexo braquial (desfiladeiro torácico) ou lombossacral (não inclui coluna cervical ou lombar)",
                     "RM - Pelve (não inclui articulações coxofemorais)"] {
            XCTAssertEqual(regions(name), [], name)
            XCTAssertFalse(StudyRegion.elsewhere(in: name).isEmpty, name)
        }
        XCTAssertEqual(regions("RM DE NEUROEIXO"), [.brain, .spine])
        XCTAssertEqual(regions("RM NEURO-EIXO COM CONTRASTE"), [.brain, .spine])
        XCTAssertEqual(regions("RM JUNCAO CRANIOCERVICAL"), [.spine])
        XCTAssertEqual(regions("TC REGIAO CERVICAL"), [.spine])
    }

    /// Os nomes curtos da lista de trabalho.
    func testShortNamesOfTheSpine() {
        for name in ["RM COL CERV", "RM COL. LOMBAR", "TC COL CERV/DORS/LOMB", "RM COLUNA LS", "RM COL TOTAL", "RM LOMBOSSACRO", "RM TORACOLOMBAR", "RM CERV"] {
            XCTAssertEqual(regions(name), [.spine], name)
        }
        // «Col» também é cor, e colo.
        XCTAssertEqual(regions("ep2d_diff_ColFA"), [])
        XCTAssertEqual(regions("RM COL UTERO"), [])
        XCTAssertEqual(regions("TC COL FEMUR"), [])
        for (one, other) in [("RM COLUNA CERV", "RM COLUNA LOMBAR"), ("RM COL CERV", "RM COL LOMBAR"), ("RM COL. CERV.", "RM COL. DORS."),
                             ("RM COLUNA LS", "RM COLUNA CERVICAL"), ("TC COLUNA L-S", "TC COLUNA DORSAL"), ("RM COLUNA DORS", "RM COLUNA LOMB")] {
            XCTAssertFalse(StudyRegion.canMatch(one, other), "\(one) e \(other)")
            XCTAssertFalse(StudyRegion.canMatch(other, one), "\(other) e \(one)")
        }
        for (one, other) in [("RM COLUNA TORACOLOMBAR", "RM COLUNA LOMBAR"), ("RM COLUNA LS", "RM COLUNA LOMBOSSACRA"), ("RM COL CERV", "RM COLUNA CERVICAL"),
                             ("RM LOMBOSSACRO", "RM COLUNA LOMBAR"), ("RM COLUNA CERV", "RM COLUNA"), ("RM COL DORSO LOMBAR", "RM COLUNA TORACICA")] {
            XCTAssertTrue(StudyRegion.canMatch(one, other), "\(one) e \(other)")
        }
        XCTAssertEqual(StudyPart.firstDisc(series: "SAG T2", exam: "RM COL CERV"), .c2c3)
        XCTAssertEqual(StudyPart.firstDisc(series: "SAG T2", exam: "RM COL DORS"), .t12l1)
    }

    func testOtherNamesOfTheHead() {
        XCTAssertEqual(regions("RM FOSSA POSTERIOR"), [.brain])
        XCTAssertEqual(regions("TC CRANIANA"), [.brain])
        XCTAssertEqual(regions("TC DE CONDUTO AUDITIVO INTERNO"), [.ears])
        XCTAssertEqual(regions("RM CONDUTOS AUDITIVOS"), [.ears])
        XCTAssertEqual(regions("TC FOSSA ILIACA"), [])
    }

    /// "Temporal" sozinho é o lobo, não o osso.
    func testTemporalLobeIsNotTemporalBone() {
        XCTAssertEqual(regions("RM ENCEFALO EPILEPSIA TEMPORAL"), [.brain])
        XCTAssertEqual(regions("TC OSSO TEMPORAL"), [.ears])
    }

    private func s(_ description: String, _ modality: String = "MR", body: String? = nil) -> SeriesInfo {
        var header = DicomHeader()
        header.bodyPart = body
        return SeriesInfo(uid: description, description: description, modality: modality, imageCount: 20, seriesNumber: nil, header: header)
    }

    /// Um nome da tabela lista opções; o que foi feito, quem diz são as séries.
    func testNamesWithOptionsAreMadePreciseByTheSeries() {
        let spine = "RM - Coluna cervical ou dorsal ou lombar"
        XCTAssertEqual(StudyRegion.precise(spine, series: [s("localizer cervical"), s("t2_tse_sag_lombar"), s("t1_tse_sag_lombar")]), "COLUNA LOMBAR")
        XCTAssertEqual(StudyRegion.precise(spine, series: [s("SAG T2 FSE", body: "CSPINE"), s("AX T2 FSE", body: "CSPINE")]), "COLUNA CERVICAL")
        XCTAssertEqual(StudyRegion.precise(spine, series: [s("SAG T2", body: "LSSPINE")]), "COLUNA LOMBOSSACRA")
        XCTAssertEqual(StudyRegion.precise(spine, series: [s("SAG T2 CERVICAL"), s("SAG T2 DORSAL")]), "COLUNA CERVICAL E TORACICA")
        // O nome da série é escrito para o exame; o cabeçalho pode ter ficado do protocolo de fábrica.
        XCTAssertEqual(StudyRegion.precise(spine, series: [s("SAG T2 CERVICAL", body: "LSPINE")]), "COLUNA CERVICAL")
        XCTAssertEqual(StudyRegion.precise(spine, series: [s("SAG T2", body: "SPINE")]), spine, "as séries não dizem")
        let head = "TC - Crânio ou sela túrcica ou órbitas"
        XCTAssertEqual(StudyRegion.precise(head, series: [s("ORBITAS OSSO 1.0", "CT"), s("ORBITAS COR", "CT")]), "ORBITAS")
        XCTAssertEqual(StudyRegion.precise(head, series: [s("Cerebrum 5.0", "CT", body: "HEAD")]), "CRANIO")
        XCTAssertEqual(StudyRegion.precise(head, series: [s("CRANIO 5.0", "CT"), s("ORBITAS 1.0", "CT")]), "CRANIO E ORBITAS")
        XCTAssertEqual(StudyRegion.precise(head, series: [s("AX 5.0", "CT", body: "CSPINE")]), head, "não é uma das opções")
        XCTAssertEqual(StudyRegion.precise("RM COLUNA LOMBAR", series: [s("SAG T2 CERVICAL")]), "RM COLUNA LOMBAR", "o nome não dá opções")
        XCTAssertNil(StudyRegion.precise(nil, series: []))
        // O protocolo é o do que foi feito.
        XCTAssertEqual(StudyRegion.regions(study: head, series: [s("ORBITAS OSSO 1.0", "CT")]), [.orbits])
        XCTAssertEqual(StudyRegion.regions(study: head, series: [s("AX 5.0", "CT")]), [.brain], "sem pista, a primeira opção")
    }

    /// Exames do resto do corpo não são de neuro, mesmo com difusão nas séries ou angio no nome.
    func testRestOfTheBody() {
        for name in ["TC TORAX", "RM JOELHO DIREITO", "TC ABDOME TOTAL", "ANGIO TC DE ARTERIAS PULMONARES", "ANGIO TC DA AORTA ABDOMINAL", "RM DAS MAMAS",
                     "ANGIO-TC DE MEMBROS INFERIORES", "RM QUADRIL", "RM DO PE ESQUERDO", "RM DE PROSTATA", "ANGIOTOMOGRAFIA DE CORONARIAS"] {
            XCTAssertEqual(regions(name), [], name)
            XCTAssertEqual(StudyRegion.regions(study: name, series: [s("AX DWI b800"), s("AX T2")]), [], name)
        }
        XCTAssertEqual(StudyRegion.regions(study: "RM 1.5T", series: [s("AX DWI b800", body: "ABDOMEN")]), [], "pela parte do corpo do cabeçalho")
        XCTAssertEqual(regions("TC CRANIO, TORAX E ABDOME"), [.brain])
        XCTAssertEqual(regions("ANGIO TC DE TRONCOS SUPRA-AORTICOS"), [.vessels])
        XCTAssertEqual(regions("ANGIO TC DE AORTA E CAROTIDAS"), [.vessels])
        XCTAssertEqual(regions("RM HIPOFISE"), [.sella], "HIP é quadril em inglês, e só a palavra inteira")
        XCTAssertEqual(regions("RM PESCOCO"), [.neck])
        XCTAssertEqual(regions("RM ARTICULACOES TEMPOROMANDIBULARES"), [.face])
        XCTAssertEqual(StudyRegion.regions(study: "RM PERFUSAO", series: [s("AX DWI")]), [.brain], "PE é pé, e só a palavra inteira")
    }

    /// Sem nome de exame que ajude: vale a parte do corpo do cabeçalho e, por fim, as sequências.
    func testFallbacks() {
        XCTAssertEqual(StudyRegion.regions(study: "RM 3T", series: [s("SAG T2", body: "LSPINE"), s("SAG T1", body: "LSPINE")]), [.spine])
        XCTAssertEqual(StudyRegion.regions(study: nil, series: [s("AX", body: "HEAD")]), [.brain])
        XCTAssertEqual(StudyRegion.regions(study: "", series: [s("AX FLAIR"), s("AX DWI"), s("SAG T1")]), [.brain])
        XCTAssertEqual(StudyRegion.regions(study: "", series: [s("SAG T2"), s("SAG STIR"), s("AX T2")]), [.spine])
        XCTAssertEqual(StudyRegion.regions(study: "", series: [s("CRANIO 5.0", "CT")]), [.brain])
        XCTAssertEqual(StudyRegion.regions(study: "", series: [s("AX 1.0", "CT")]), [])
        // O nome do exame ganha da parte do corpo, que muitos aparelhos deixam errada.
        XCTAssertEqual(StudyRegion.regions(study: "RM COLUNA CERVICAL", series: [s("SAG T2", body: "HEAD")]), [.spine])
    }
}

final class HeaderClassificationTests: XCTestCase {
    private func kind(_ description: String, _ modality: String = "MR", _ edit: (inout DicomHeader) -> Void) -> SequenceKind {
        var header = DicomHeader()
        edit(&header)
        return SeriesClassifier.classify(SeriesInfo(uid: "x", description: description, modality: modality, imageCount: 20,
                                                    seriesNumber: nil, header: header))
    }

    func testNames() {
        func name(_ d: String, _ m: String = "MR") -> SequenceKind { SeriesClassifier.classify(description: d, modality: m) }
        XCTAssertEqual(name("t2_tirm_sag"), .stir)
        XCTAssertEqual(name("Sag STIR"), .stir)
        XCTAssertEqual(name("AX T2 FS"), .stir)
        XCTAssertEqual(name("Ax T2 FLAIR FS"), .flair)
        XCTAssertEqual(name("AX T2 CISS 3D"), .cisternography)
        XCTAssertEqual(name("TOF_3D_multi-slab_MIP_COR"), .mip)
        XCTAssertEqual(name("MIP AX 10mm", "CT"), .mip)
        XCTAssertEqual(name("t2_tse_sag"), .t2)
    }

    func testMRWithUnknownName() {
        XCTAssertEqual(kind("AXIAL 1") { $0.repetitionTimeMS = 9000; $0.echoTimeMS = 85; $0.inversionTimeMS = 2500 }, .flair)
        XCTAssertEqual(kind("SAGITAL") { $0.repetitionTimeMS = 4000; $0.echoTimeMS = 60; $0.inversionTimeMS = 160 }, .stir)
        XCTAssertEqual(kind("AXIAL 2") { $0.repetitionTimeMS = 4500; $0.echoTimeMS = 100 }, .t2)
        XCTAssertEqual(kind("AXIAL 3") { $0.repetitionTimeMS = 500; $0.echoTimeMS = 10 }, .t1)
        XCTAssertEqual(kind("AXIAL 4") { $0.repetitionTimeMS = 500; $0.echoTimeMS = 10; $0.contrastAgent = "GADOLINIO" }, .t1Contrast)
        XCTAssertEqual(kind("AXIAL 5") { $0.repetitionTimeMS = 5000; $0.echoTimeMS = 90; $0.imageType = ["ORIGINAL", "PRIMARY", "DIFFUSION"] }, .other)
        XCTAssertEqual(kind("AXIAL 6") { _ in }, .other)
    }

    func testTirmIsDecidedByInversionTime() {
        XCTAssertEqual(kind("t2_tirm_tra") { $0.inversionTimeMS = 2500 }, .flair)
        XCTAssertEqual(kind("t2_tirm_tra") { $0.inversionTimeMS = 150 }, .stir)
    }

    func testContrastFromHeader() {
        XCTAssertEqual(kind("t1_mprage_sag") { $0.contrastAgent = "Gadovist" }, .t1Contrast)
        XCTAssertEqual(kind("t1_mprage_sag") { $0.contrastAgent = "NONE" }, .t1)
        XCTAssertEqual(kind("t2_tse_tra") { $0.contrastAgent = "Gadovist" }, .t2)
        // "PÓS" o quê: o contraste, a menos que o nome diga outra coisa.
        XCTAssertEqual(kind("AX T1 POST: Processed") { _ in }, .t1Contrast)
        XCTAssertEqual(kind("AX T1 FOSSA POST") { _ in }, .t1)
        XCTAssertEqual(kind("AX T1 POS-OP") { _ in }, .t1)
        // O nome do contraste vazio, e o resto preenchido.
        XCTAssertEqual(kind("Tsp Sag T1") { $0.contrastIngredient = "GADAVIST" }, .t1Contrast)
        XCTAssertEqual(kind("Tsp Sag T1") { $0.contrastDose = 5.3 }, .t1Contrast)
        XCTAssertEqual(kind("Tsp Sag T1") { $0.contrastDose = 0 }, .t1)
        XCTAssertEqual(kind("Sag T1") { $0.contrastRoute = "Intravenous route" }, .t1Contrast)
        // A via vem às vezes preenchida em todas as séries: a que se diz de antes continua sendo.
        XCTAssertEqual(kind("Ax T1 Pre") { $0.contrastRoute = "IV" }, .t1)
        // O nome copiado da série de antes, com o contraste já injetado.
        XCTAssertEqual(kind("T1_TRA_STACK PRE") { $0.contrastIngredient = "GADAVIST" }, .t1Contrast)
    }

    /// A fase no nome da série de tomografia. "ARTERIAL" e "VENOSA" já eram de angio.
    func testCTPhases() {
        func name(_ d: String, _ m: String) -> SequenceKind { SeriesClassifier.classify(description: d, modality: m) }
        XCTAssertEqual(name("Venous Phase 5.0 B20f", "CT"), .ctContrast)
        XCTAssertEqual(name("PESCOCO TARDIA", "CT"), .ctContrast)
        XCTAssertEqual(name("FASE ARTERIAL", "CT"), .cta)
        XCTAssertEqual(name("PRE VENOUS", "CT"), .ctBrain)
    }

    func testCTKernels() {
        for bone in ["H60s", "B70f", "Hr64h", "BONEPLUS", "FC30", "YD"] {
            XCTAssertEqual(kind("Cranio 1.0", "CT") { $0.kernel = bone }, .ctBone, bone)
        }
        for soft in ["H31s", "Br40f", "STANDARD", "SOFT", "FC21", "UB", "LUNG"] {
            XCTAssertEqual(kind("Cranio 1.0", "CT") { $0.kernel = soft }, .ctBrain, soft)
        }
        XCTAssertEqual(kind("Cranio", "CT") { $0.imageType = ["ORIGINAL", "PRIMARY", "LOCALIZER"] }, .localizer)
    }

    func testPlane() {
        var s = SeriesInfo(uid: "x", description: "t2_tse_sag", modality: "MR", imageCount: 1, seriesNumber: nil)
        XCTAssertEqual(s.plane, .sagittal)
        s.header = DicomHeader()
        XCTAssertEqual(s.plane, .sagittal)
        s.header?.orientation = [1, 0, 0, 0, 1, 0]
        XCTAssertEqual(s.plane, .axial, "o cabeçalho ganha do nome")
    }
}
