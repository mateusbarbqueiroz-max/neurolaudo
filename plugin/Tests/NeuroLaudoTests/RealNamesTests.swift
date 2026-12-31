//  Nomes de séries e de exames de aparelhos de verdade, tirados do acervo público e anonimizado Imaging Data Commons (só os nomes e os
//  tempos das sequências; nenhuma imagem e nenhum dado de paciente). Os nomes em português são variações usadas no Brasil.

import XCTest
@testable import NeuroLaudo

final class RealNamesTests: XCTestCase {
    private func check(_ names: [String], _ kind: SequenceKind, _ modality: String = "MR", line: UInt = #line) {
        for name in names {
            XCTAssertEqual(SeriesClassifier.classify(description: name, modality: modality), kind, "«\(name)»", line: line)
        }
    }

    func testLocalizers() {
        check(["3-pl T2* FGRE S", "3 pl T2* FGRE", "3-pl LOC", "LOC 3 PLANOS", "Scano L-Spine_SAG", "SCANO  2.0", "SmartBrain", "ASSET CALIB.",
               "COUNTING", "CONTAGEM", "3-PLANE/C-SPINE", "MobiView SURVEY_SAG", "I_AAspine_scout_CPR"], .localizer)
    }

    func testCountingSeriesWithAWeightingIsStillThatSequence() {
        check(["T1 SAG COUNTING", "Sag T1 Lower Counting"], .t1)
        check(["SAG T2 CONTAGEM"], .t2)
    }

    /// O DRIVE da Philips é um pulso a mais, e não uma cisternografia, quando a sequência é um TSE comum.
    func testDriveOfAPlainTSEIsT2() {
        check(["T2W_TSE  DRIVE SAG LSP", "T2W_TSE Drive Sag", "T2W_TSE Drive cor"], .t2)
        check(["_T2_T2_3D_DRIVE_TRA", "_T2_T2W_DRIVE_HR Tra", "T2W_3D_TSE_DRIVE", "bTFE", "B-TFE SAG", "3D_bFFE AX"], .cisternography)
    }

    func testGradientEchoOfTheCervicalSpine() {
        check(["T2 Axial mFFE_TRA_Stack SAT", "Ax 3D COSMIC", "Cspine Ax 3D COSMIC", "M-FFE AX"], .t2Star)
    }

    func testWordsWrittenTogether() {
        check(["AXT1", "CORT1 JT TO JT", "T1Pre", "sT1W_TSE"], .t1)
        check(["AXT2", "T2Prop", "T2Post", "sAX T2IP", "sT2W_TSE"], .t2)
        check(["T1Post", "T1Post2", "AXT1POST", "_T1_t1_mpr_tra_p2_iso_postGd", "3D_AX_T1_postcontrast", "AXIAL T1 POSCONTRASTE"], .t1Contrast)
        check(["3D_AX_T1_precontrast"], .t1)
        check(["T2FLAIR", "AXFLAIR"], .flair)
        check(["COR T2FS", "sAX T2Water"], .stir)
    }

    func testContrastAfterAPlusSign() {
        check(["SAG T1+C", "SAG T1 SE+C", "COR T1 SE+C F.S.", "_T1_ax T1 FSE 3mm +gad", "_T1_AX T1 FS 2.5 MM + C", "_T1_t1vol+gad cor mpr",
               "_T1_Ax FSPGR BRAVO+C", "Axfspgr +c T-SPINE", "C+Ax LAVA 1.5 ASSET", "+C AX 3D SPGR"], .t1Contrast)
        check(["PRE Ax LAVA  1.5 ASSET", "eTHRIVE"], .t1)
    }

    func testFatSuppressionWrittenInOtherWays() {
        check(["sSag T2 water", "sT2 WATER SAG", "AX T2 F/S", "AXIAL T2 F/SAT THRU MASS", "SAG T2 FSAT", "COR FSEIR JT TO JT"], .stir)
        check(["SAG T2 NO FAT (T12 TO S2)"], .t2)
    }

    /// As quatro imagens de uma sequência Dixon: só a de água tem a gordura suprimida, e a em fase é a sequência comum.
    func testPartsOfADixonSequence() {
        check(["t2_tse_dixon_sag_W", "WATER: Sag T2 FSE IDEAL", "t2_tse_dixon_sag"], .stir)
        check(["t2_tse_dixon_sag_in", "InPhase: Sag T2 FSE IDEAL", "sIP Ax T2W_mDIXON_TSE"], .t2)
        check(["t2_tse_dixon_sag_opp", "t2_tse_dixon_sag_F", "FAT: Sag T2 FSE IDEAL", "OutPhase: Sag T2 FSE IDEAL", "ssT1 AX 3D DIXON FAT ONLY",
               "smDIXON-OUT PHASE", "AX VIBE DIXON PRE_opp"], .other)
        check(["swater  Ax T1W_mDIXON_TSE", "sIP Ax T1W_mDIXON_TSE", "AX VIBE DIXON PRE_W"], .t1)
        check(["sPost Water Ax T1W mDIXON TSE", "ssIP Post Upper Ax T1W_mDIXON_TSE", "AX VIBE DIXON VENOUS POST_W"], .t1Contrast)
    }

    func testSubtractionsAndMapsAreNotTheSequence() {
        check(["axial_t1_mprage_post_gad_SUB", "VIBE COR POST 7 MIN DELAY_W_SUB", "ssubtracted_image_Ax_T1_SE_PRE_CLEAR", "T1 POS SUBTRACAO"], .other)
        check(["TWIST_SUB", "ANGIO CERVICAL SUB"], .mra)
        check(["Average_DC"], .adc)
        check(["VSWIp WIP"], .swi)
    }

    /// Nomes que já eram reconhecidos e têm de continuar.
    func testNamesThatWereAlreadyRight() {
        check(["Ax T2 frFSE", "t2_tse_sag 3mm L-Spine", "Tsp Sag T2", "FL:A/AX LWR STK T2 FRFSE", "T2 Sag Cube 3D  reform ax& obl", "2D_AX_T2_BLADE",
               "COR T2 HASTE", "T2 AX 2DFL"], .t2)
        check(["t1_tse_dark-fluid_sag 3mm", "Sag T1 FSE", "t1_fl3d_tra_gk_v1", "T1W_TSE SAG LUMBAR", "3D_SAG_T1_MP2RAGE"], .t1)
        check(["T1 SAG FS POST", "Post SAG T1 repeat", "t1_se_tra_3mm_gad", "SAG BRAVO POST", "Sag T1 FS +C"], .t1Contrast)
        check(["STIR SAG", "t2_tse_stir_sag_p2 3mm", "SAG T2 FS", "T2 STIR SAG LSP"], .stir)
        check(["RAPID Sag DWI", "ep2d_diff_3scan_trace_p2", "Ax DWI", "B1000", "B2000", "dDWI_og SENSE"], .dwi)
        check(["CSAI_T2 SAG VISTA 3D", "_T2_t2_spc_tra_iso_0.5"], .t2)
        check(["_T2_t2_ci3d_tra_1.5mm_v2_448", "_T2_t2_ciss3d_tra", "_T2_t2_3dciss_tra", "FIESTA AX"], .cisternography)
    }

    func testCTWithoutContrast() {
        check(["BRAIN W/O CONTRAST", "NON-CONTRAST", "Recon 2: BRAIN W/O CONTRAST", "SFT TISSUE Body SFT TISSUE Non /Contrast", "UNENHANCED Head 5.0",
               "Head WO 5mm", "CRANIO S/ CONTRASTE", "CRANIO S/C", "CRANIO S CONTRASTE 5.0", "CRANIO SEM", "PESCOCO NAO CONTRASTADO", "PRE CONTRASTE"],
              .ctBrain, "CT")
    }

    func testCTWithContrast() {
        check(["ENHANCED Head 5.0", "Body 5.0 CE", "With Contrast", "NECK/CHEST WITH CONT", "CRANIO C/ CONTRASTE", "CRANIO C/C", "CRANIO COM CONTRASTE",
               "PESCOCO CONTRASTADO", "PESCOCO POS", "CAP  With  5.0  B31f", "+C", "C+ C/A/P"], .ctContrast, "CT")
    }

    // MARK: com o cabeçalho

    private func series(_ name: String, images: Int = 20, _ modality: String = "MR", _ fill: (inout DicomHeader) -> Void) -> SeriesInfo {
        var header = DicomHeader()
        fill(&header)
        return SeriesInfo(uid: name, description: name, modality: modality, imageCount: images, seriesNumber: 1, header: header)
    }

    /// Hitachi: "L-Spine_SAG", cinco cortes com tempos de T2.
    func testAShortSeriesWithoutASequenceNameIsALocalizer() {
        let scout = series("L-Spine_SAG", images: 5) { $0.repetitionTimeMS = 2300; $0.echoTimeMS = 150; $0.imageType = ["ORIGINAL", "PRIMARY", "OTHER"] }
        XCTAssertEqual(SeriesClassifier.classify(scout), .localizer)
        let counting = series("SAG T1 COUNTING", images: 5) { $0.repetitionTimeMS = 350; $0.echoTimeMS = 14 }
        XCTAssertEqual(SeriesClassifier.classify(counting), .localizer)
        // Um exame de poucas imagens, com nome, continua o que é.
        XCTAssertEqual(SeriesClassifier.classify(series("AX T2", images: 5) { $0.repetitionTimeMS = 4000; $0.echoTimeMS = 100 }), .t2)
    }

    /// O cabeçalho diz qual das imagens Dixon é, mesmo quando o nome não diz.
    func testDixonPartOfTheHeader() {
        func kind(_ name: String, _ type: [String]) -> SequenceKind {
            SeriesClassifier.classify(series(name) { $0.imageType = type; $0.repetitionTimeMS = 3000; $0.echoTimeMS = 90 })
        }
        XCTAssertEqual(kind("Sag T2 TSE", ["DERIVED", "PRIMARY", "W", "W", "DERIVED"]), .stir)
        XCTAssertEqual(kind("t2_tse_dixon_sag", ["ORIGINAL", "PRIMARY", "M", "IN_PHASE", "NORM"]), .t2)
        XCTAssertEqual(kind("t2_tse_dixon_sag", ["ORIGINAL", "PRIMARY", "M", "WATER", "NORM"]), .stir)
        XCTAssertEqual(kind("t2_tse_dixon_sag", ["ORIGINAL", "PRIMARY", "M", "FAT", "NORM"]), .other)
        XCTAssertEqual(kind("t2_tse_dixon_sag", ["ORIGINAL", "PRIMARY", "M", "OPP_PHASE", "NORM"]), .other)
        XCTAssertEqual(kind("t1_tse_dixon_tra", ["ORIGINAL", "PRIMARY", "M", "WATER", "NORM"]), .t1)
    }

    /// Mapas e eco-planares de nome desconhecido têm tempos de T2.
    func testMapsAndEchoPlanarAreNotT2() {
        func kind(_ name: String, _ type: [String], epi: Bool = false) -> SequenceKind {
            SeriesClassifier.classify(series(name) { $0.imageType = type; $0.isEchoPlanar = epi; $0.repetitionTimeMS = 8000; $0.echoTimeMS = 85 })
        }
        XCTAssertEqual(kind("faFA", ["ORIGINAL", "PRIMARY", "FA_UNSPECIFIED", "FA", "UNSPECIFIED"]), .other)
        XCTAssertEqual(kind("MOTOR", ["ORIGINAL", "PRIMARY", "M"], epi: true), .other)
        XCTAssertEqual(kind("SEQ 7", ["ORIGINAL", "PRIMARY", "M"]), .t2)
        XCTAssertEqual(kind("AX MPR", ["DERIVED", "PRIMARY", "MPR", "M", "SE"]), .t2)
        XCTAssertEqual(kind("mapa", ["DERIVED", "PRIMARY", "M"]), .other)
    }

    /// Na coluna, "T1" e "T2" também são vértebras.
    func testVertebraeAreNotTheWeighting() {
        check(["T2_TSE ax Foramen Magnum To T1", "AX T2 C2-T1", "C2-T1 AX T2", "AX T2 T1-T6", "AX T2 C3 A T1", "T2W_TSE AX C2-T1", "AX T2 TSE C7/T1"], .t2)
        check(["AX T1 C2-T1", "AX T1 T2-T8", "T1 SAG C7-T2", "C_Ax_T1_T1_T6", "C_Sag_T1_T6_S3", "Sag_T1_C1_T6"], .t1)
        check(["AX T1 T2-T8 POS GD", "_T1_Ax FSPGR T1 +C", "Ax T1 Fs AddPost"], .t1Contrast)
        check(["T2 FFE ax Foramen Magnum To T1", "AX T2* C2-T1"], .t2Star)
        check(["SAG STIR C2-T1"], .stir)
    }

    /// "COR SPACE POST", com tempos de T1: o nome diz o contraste, e não a sequência.
    func testContrastInTheNameAndSequenceInTheHeader() {
        let post = series("COR SPACE POST", images: 179) { $0.repetitionTimeMS = 700; $0.echoTimeMS = 15; $0.imageType = ["DERIVED", "PRIMARY", "M", "PARALLEL"] }
        XCTAssertEqual(SeriesClassifier.classify(post), .t1Contrast)
    }

    // MARK: exames

    func testStudyNames() {
        func found(_ name: String) -> [StudyRegion] { StudyRegion.regions(study: name, series: []) }
        XCTAssertEqual(found("_t3of3  MRI IAMS"), [.ears])
        XCTAssertEqual(found("BrainTumor"), [.brain])
        XCTAssertEqual(found("Avanto RoutineHead"), [.brain])
        XCTAssertEqual(found("MRI NECK SPINE W/O DYE"), [.spine])
        XCTAssertEqual(found("MRI_lumbarspine"), [.spine])
        XCTAssertEqual(found("LSSPINE"), [.spine])
        XCTAssertEqual(found("ct_headneck"), [.neck])
        // O PET-CT vai da base do crânio à coxa e não é exame de crânio.
        for name in ["PET CT SKULL BASE TO MID THIGH", "PETCT_SkullMidThigh", "CT_skull_mid_thigh", "PT_CT_skull_to_thigh"] {
            XCTAssertEqual(found(name), [], name)
        }
        XCTAssertEqual(found("RM CRANIO (ENCEFALO)"), [.brain])
        XCTAssertEqual(found("TC COLUNA CERVICAL OU DORSAL OU LOMBAR"), [.spine])
    }
}
