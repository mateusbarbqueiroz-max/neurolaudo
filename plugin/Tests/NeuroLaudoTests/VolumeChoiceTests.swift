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
}
