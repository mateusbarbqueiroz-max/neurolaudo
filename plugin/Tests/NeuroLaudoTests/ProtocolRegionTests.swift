import XCTest
@testable import NeuroLaudo

/// Quais séries abrem em cada tipo de exame, com nomes no estilo dos fabricantes.
final class ProtocolRegionTests: XCTestCase {
    private func s(_ uid: String, _ description: String, _ modality: String = "MR", images: Int = 25, kernel: String? = nil,
                   agent: String? = nil) -> SeriesInfo {
        var header: DicomHeader?
        if kernel != nil || agent != nil {
            header = DicomHeader()
            header?.kernel = kernel
            header?.contrastAgent = agent
        }
        return SeriesInfo(uid: uid, description: description, modality: modality, imageCount: images, seriesNumber: nil, header: header)
    }

    private func open(_ study: String, _ series: [SeriesInfo]) throws -> [String] {
        let proto = try XCTUnwrap(NeuroProtocols.protocolFor(study: study, series: series), study)
        return NeuroProtocols.select(proto, from: series).series.map(\.uid)
    }

    func testBrainMRIncludesT2() throws {
        let series = [
            s("loc", "localizer", images: 3), s("dwi", "ep2d_diff_3scan_trace_p2_TRACEW"), s("adc", "ep2d_diff_3scan_trace_p2_ADC"),
            s("flair", "t2_tirm_tra_dark-fluid"), s("t2", "t2_tse_tra_512"), s("swi", "SWI_Images"),
            s("t1", "t1_mprage_sag_p2_iso", images: 176), s("gd", "t1_mprage_sag_p2_iso_GD", images: 176),
        ]
        XCTAssertEqual(try open("RM ENCEFALO", series), ["flair", "dwi", "adc", "swi", "t2", "t1", "gd"])
    }

    /// Antes, uma RM de coluna abria só o T1.
    func testSpineMR() throws {
        let lumbar = [
            s("loc", "localizer", images: 3), s("st2", "t2_tse_sag"), s("st1", "t1_tse_sag"), s("stir", "t2_tirm_sag"),
            s("at2", "t2_tse_tra"), s("at1", "t1_tse_tra"),
        ]
        XCTAssertEqual(try open("RM COLUNA LOMBAR", lumbar), ["st2", "st1", "stir", "at2", "at1"])
        let cervical = [
            s("st2", "Sag T2 FSE"), s("st1", "Sag T1 FSE"), s("stir", "Sag STIR"), s("at2", "Ax T2 FSE"), s("merge", "Ax MERGE"),
            s("gd", "Sag T1 FSE +C"),
        ]
        XCTAssertEqual(try open("RESSONANCIA MAGNETICA DA COLUNA CERVICAL", cervical), ["st2", "st1", "stir", "at2", "merge", "gd"])
    }

    func testSellaMR() throws {
        let series = [
            s("st1", "t1_tse_sag"), s("ct1", "t1_tse_cor"), s("ct2", "t2_tse_cor"), s("din", "t1_tse_cor_dinamico", agent: "GADOLINIO"),
            s("cgd", "t1_tse_cor_GD"), s("sgd", "t1_tse_sag_GD"),
        ]
        XCTAssertEqual(try open("RM SELA TURCICA", series), ["ct2", "ct1", "cgd", "st1", "sgd", "din"])
    }

    func testAngioMR() throws {
        let series = [
            s("tof", "TOF_3D_multi-slab", images: 160), s("mc", "TOF_3D_multi-slab_MIP_COR"), s("ms", "TOF_3D_multi-slab_MIP_SAG"),
        ]
        XCTAssertEqual(try open("ANGIO RM ARTERIAL CEREBRAL", series), ["tof", "mc", "ms"])
    }

    func testHeadCT() throws {
        let series = [
            s("topo", "Topograma 0.6 T20s", "CT", images: 1), s("par", "Cranio 5.0 H31s", "CT", images: 32, kernel: "H31s"),
            s("fino", "Cranio 1.0 H31s", "CT", images: 160, kernel: "H31s"), s("osso", "Cranio 1.0 H60s", "CT", images: 160, kernel: "H60s"),
            s("cor", "Cor 3.0", "CT", images: 60, kernel: "H31s"), s("sag", "Sag 3.0", "CT", images: 60, kernel: "H31s"),
            s("dose", "Patient Protocol", "CT", images: 1),
        ]
        // O parênquima é o corte grosso, que é o de leitura; o fino fica para o MPR.
        XCTAssertEqual(try open("TC CRANIO", series), ["par", "cor", "sag", "osso"])
    }

    func testSpineCT() throws {
        let series = [
            s("ap", "AX PARTES MOLES", "CT"), s("ao", "AX OSSO", "CT"), s("so", "SAG OSSO", "CT"), s("co", "COR OSSO", "CT"),
        ]
        XCTAssertEqual(try open("TC COLUNA LOMBO-SACRA", series), ["so", "ao", "ap", "co"])
    }

    func testFaceCT() throws {
        let series = [
            s("ao", "AX OSSO 1.0", "CT"), s("co", "COR OSSO 1.0", "CT"), s("ap", "AX PARTES MOLES 3.0", "CT"), s("so", "SAG OSSO 1.0", "CT"),
        ]
        XCTAssertEqual(try open("TC SEIOS DA FACE", series), ["co", "ao", "so", "ap"])
    }

    func testAngioCT() throws {
        let series = [
            s("scout", "SCOUT", "CT", images: 1), s("sem", "AX CRANIO SEM CONTRASTE", "CT"), s("angio", "ANGIO 0.6", "CT", images: 400),
            s("ma", "MIP AX 10mm", "CT"), s("mc", "MIP COR", "CT"), s("ms", "MIP SAG", "CT"),
        ]
        XCTAssertEqual(try open("ANGIO TC ARTERIAL CERVICAL E INTRACRANIANA", series), ["angio", "ma", "mc", "ms", "sem"])
    }

    /// Exame de duas regiões no mesmo pedido: a primeira abre, sem misturar séries da outra.
    func testCombinedStudyKeepsRegionsApart() throws {
        let series = [
            s("flair", "AX FLAIR"), s("t2", "AX T2 ENCEFALO"), s("ct2", "SAG T2 COLUNA CERVICAL"), s("ct1", "SAG T1 COLUNA CERVICAL"),
            s("cax", "AX T2 COLUNA CERVICAL"),
        ]
        XCTAssertEqual(try open("RM ENCEFALO E COLUNA CERVICAL", series), ["flair", "t2"])
        let all = NeuroProtocols.protocolsFor(study: "RM ENCEFALO E COLUNA CERVICAL", series: series)
        XCTAssertEqual(all.map(\.region), [.brain, .spine])
        XCTAssertEqual(NeuroProtocols.select(all[1], from: series).series.map(\.uid), ["ct2", "ct1", "cax"])
    }

    /// Exame de outra região (um joelho, por exemplo) não tem protocolo: abre como o IsiX abriria.
    func testUnknownRegionHasNoProtocol() {
        XCTAssertNil(NeuroProtocols.protocolFor(study: "RM JOELHO DIREITO", series: [s("a", "SAG DP FS"), s("b", "COR T1")]))
        XCTAssertNil(NeuroProtocols.protocolFor(study: "US CAROTIDAS", series: [s("a", "x", "US")]))
    }

    /// O que falta só é avisado quando faz falta: SWI ausente sim, plano extra não.
    func testOptionalSlotsAreNotReported() throws {
        let series = [s("st2", "t2_tse_sag"), s("st1", "t1_tse_sag")]
        let proto = try XCTUnwrap(NeuroProtocols.protocolFor(study: "RM COLUNA LOMBAR", series: series))
        XCTAssertEqual(NeuroProtocols.select(proto, from: series).missing, ["STIR sagital", "T2 axial"])
    }
}
