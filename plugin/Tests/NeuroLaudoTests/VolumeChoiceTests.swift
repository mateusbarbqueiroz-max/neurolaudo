import XCTest
@testable import NeuroLaudo

/// De que série sai o MPR quando a apontada tem cortes grossos.
final class VolumeChoiceTests: XCTestCase {
    private func series(_ name: String, mm: Double?, count: Int, number: Int = 1, modality: String = "MR", frame: String? = "1", is3D: Bool = false,
                        kernel: String? = nil, from low: Double = -80, to high: Double = 90) -> SeriesInfo {
        var header = DicomHeader()
        header.sliceThicknessMM = mm
        header.frameOfReference = frame
        header.isVolumetric = is3D
        header.kernel = kernel
        return SeriesInfo(uid: name, description: name, modality: modality, imageCount: count, seriesNumber: number, header: header, coverage: low...high)
    }

    private func names(_ pointed: SeriesInfo, _ others: [SeriesInfo], at height: Double = 20) -> [String] {
        VolumeChoice.candidates(for: pointed, at: height, among: [pointed] + others).map(\.description)
    }

    func testTheContrastT1ComesFirst() {
        let flair = series("Ax T2 FLAIR", mm: 5, count: 30)
        let others = [series("t1_mprage_sag_p2_iso", mm: 1, count: 176, is3D: true), series("t1_mprage_sag_p2_iso_GD", mm: 1, count: 176, is3D: true),
                      series("SWI_Images", mm: 2, count: 72, is3D: true), series("ep2d_diff_ADC", mm: 2, count: 60), series("Ax T2", mm: 4, count: 30)]
        XCTAssertEqual(names(flair, others), ["t1_mprage_sag_p2_iso_GD", "t1_mprage_sag_p2_iso", "SWI_Images"])
    }

    /// Apontada no T2 da coluna, a mesma sequência em 3D serve melhor do que o T1.
    func testTheSameSequenceComesBeforeTheOthers() {
        let axial = series("Ax T2", mm: 3, count: 24)
        XCTAssertEqual(names(axial, [series("Sag T1 SPACE", mm: 0.9, count: 64, is3D: true), series("Sag T2 SPACE", mm: 0.9, count: 64, is3D: true)]),
                       ["Sag T2 SPACE", "Sag T1 SPACE"])
    }

    /// Com o paciente reposicionado, as coordenadas de uma série não valem na outra.
    func testOnlyInTheSameCoordinates() {
        let flair = series("Ax T2 FLAIR", mm: 5, count: 30)
        XCTAssertEqual(names(flair, [series("t1_mprage_GD", mm: 1, count: 176, frame: "2", is3D: true), series("t1_mprage", mm: 1, count: 176, is3D: true)]),
                       ["t1_mprage"])
    }

    /// O CISS dos condutos não mostra uma lesão do vértice.
    func testItMustCoverThePoint() {
        let flair = series("Ax T2 FLAIR", mm: 5, count: 30), ciss = series("t2_ci3d_tra_CISS", mm: 0.7, count: 64, is3D: true, from: -40, to: 5)
        XCTAssertEqual(names(flair, [ciss], at: 60), [])
        XCTAssertEqual(names(flair, [ciss], at: -20), ["t2_ci3d_tra_CISS"])
    }

    /// Da série adquirida, e não da reformatação dela, que tem menos cortes.
    func testTheAcquiredSeriesBeforeItsReformation() {
        let flair = series("Ax T2 FLAIR", mm: 5, count: 30)
        XCTAssertEqual(names(flair, [series("T1 MPRAGE MPR COR", mm: 1, count: 120, number: 9, is3D: true), series("T1 MPRAGE", mm: 1, count: 192, number: 4, is3D: true)]).first,
                       "T1 MPRAGE")
    }

    func testOnCTTheSoftTissueComesBeforeTheBone() {
        let thick = series("CRANIO 5.0 H31s", mm: 5, count: 32, modality: "CT", kernel: "H31s")
        let thin = series("CRANIO 1.0 H31s", mm: 1, count: 160, modality: "CT", kernel: "H31s"), bone = series("CRANIO 0.6 H60s OSSO", mm: 0.6, count: 260, modality: "CT", kernel: "H60s")
        XCTAssertEqual(names(thick, [bone, thin]), ["CRANIO 1.0 H31s", "CRANIO 0.6 H60s OSSO"])
        // Apontado na janela de osso, o osso.
        let thickBone = series("CRANIO 3.0 H60s OSSO", mm: 3, count: 50, modality: "CT", kernel: "H60s")
        XCTAssertEqual(names(thickBone, [thin, bone]).first, "CRANIO 0.6 H60s OSSO")
    }

    /// Apontado em um MIP da angiografia, o ponto se vê nas imagens de que ele foi feito.
    func testFromAMIPTheAngiography() {
        let mip = series("MIP COR CTA", mm: 20, count: 40, modality: "CT"), cta = series("ANGIO CTA 0.75", mm: 0.75, count: 400, modality: "CT")
        XCTAssertEqual(names(mip, [series("CRANIO 1.0 H31s", mm: 1, count: 160, modality: "CT", kernel: "H31s"), cta]).first, "ANGIO CTA 0.75")
    }

    /// Sem a espessura no cabeçalho, julga pelo número de imagens; localizadores, MIP e perfusão nunca.
    func testWithoutTheThickness() {
        let flair = series("Ax T2 FLAIR", mm: 5, count: 30)
        XCTAssertEqual(names(flair, [series("T1 3D", mm: nil, count: 160), series("T1", mm: nil, count: 24), series("localizer", mm: 2, count: 90),
                                     series("TOF MIP", mm: 1, count: 90), series("perfusion", mm: 2, count: 900)]), ["T1 3D"])
    }

    // MARK: a do outro exame

    private func twin(_ current: SeriesInfo, _ prior: [SeriesInfo]) -> String? { VolumeChoice.twin(of: current, in: prior)?.description }

    /// O MPR mostra os três planos: o anterior em cortes finos serve, seja qual for o plano em que foi feito, e o de 5 mm do mesmo plano, não.
    func testTheTwinIsThinInAnyPlane() {
        let today = series("t1_mprage_tra_GD", mm: 1, count: 176, is3D: true), thick = series("Ax T1 GD", mm: 5, count: 24, frame: "2")
        let sagittal = series("Sag T1 BRAVO GD", mm: 1, count: 170, frame: "2", is3D: true), plain = series("Ax T1 BRAVO", mm: 1, count: 200, frame: "2", is3D: true)
        XCTAssertEqual(twin(today, [thick, plain, sagittal]), "Sag T1 BRAVO GD")
        XCTAssertNil(twin(today, [thick]))
    }

    /// Sem a mesma sequência, o T1 sem contraste no lugar do com contraste, e o contrário. As outras não se encaixam com segurança.
    func testAT1ServesForTheOther() {
        let plain = series("t1_mprage_sag", mm: 1, count: 176, is3D: true), contrast = series("t1_mprage_sag_GD", mm: 1, count: 176, is3D: true)
        let flair = series("Sag T2 FLAIR CUBE", mm: 1.2, count: 160, is3D: true), t2 = series("Sag T2 CUBE", mm: 1, count: 170, is3D: true)
        XCTAssertEqual(twin(contrast, [flair, t2, plain]), "t1_mprage_sag")
        XCTAssertEqual(twin(plain, [flair, t2, contrast]), "t1_mprage_sag_GD")
        XCTAssertNil(twin(contrast, [flair, t2]))
        XCTAssertNil(twin(flair, [t2, plain]))
        XCTAssertEqual(twin(flair, [t2, plain, series("Ax FLAIR 3D", mm: 1, count: 150, is3D: true)]), "Ax FLAIR 3D")
    }

    /// Na TC, o osso é o mesmo com contraste ou sem ele, com um filtro ou com o outro.
    func testWhichSideHasContrast() {
        let cases: [(SequenceKind, SequenceKind, Bool?)] = [(.t1, .t1Contrast, true), (.t1Contrast, .t1, false), (.ctContrast, .ctBrain, false), (.ctBone, .ctContrast, true),
                                                            (.t1, .t1, nil), (.t1Contrast, .t1Contrast, nil), (.flair, .t1Contrast, nil), (.ctBrain, .ctBone, nil)]
        for (now, before, expected) in cases { XCTAssertEqual(VolumeChoice.hasOnlyPriorContrast(now, before), expected, "\(now) \(before)") }
    }

    func testOnCTTheTwinMayHaveAnotherFilter() {
        let soft = series("CRANIO 1.0 H31s", mm: 1, count: 160, modality: "CT", kernel: "H31s"), bone = series("CRANIO 0.6 H60s OSSO", mm: 0.6, count: 260, modality: "CT", kernel: "H60s")
        let thick = series("CRANIO 5.0 H31s", mm: 5, count: 32, modality: "CT", kernel: "H31s")
        XCTAssertEqual(twin(soft, [thick, bone]), "CRANIO 0.6 H60s OSSO")
        XCTAssertEqual(twin(soft, [thick, bone, soft]), "CRANIO 1.0 H31s")
        XCTAssertNil(twin(soft, [series("t1_mprage_sag", mm: 1, count: 176, is3D: true)]))
    }
}
