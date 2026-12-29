import XCTest
@testable import NeuroLaudo

/// Quais séries o aviso de "falta abrir" cita: só as que mostram algo que o usuário ainda não viu.
final class MissedSeriesTests: XCTestCase {
    private func series(_ list: [String], modality: String) -> [SeriesInfo] {
        list.enumerated().map { SeriesInfo(uid: $1, description: $1, modality: modality, imageCount: 40, seriesNumber: $0 + 1) }
    }

    private func missed(_ all: [String], seen: Set<String>, modality: String = "CT") -> [String] {
        let list = series(all, modality: modality)
        return MainActor.assumeIsolated { ProtocolCommands.missed(list, seen: seen).map(\.uid) }
    }

    func testThinSlicesOfTheSameCTAreNotMissed() {
        let all = ["Topograma 0.6", "AX Cranio 5.0 H31s", "AX Cranio 1.0 H31s", "AX Cranio 1.0 H60s", "Cor 3.0", "Sag 3.0"]
        XCTAssertEqual(missed(all, seen: ["AX Cranio 5.0 H31s", "AX Cranio 1.0 H60s", "Cor 3.0", "Sag 3.0"]), [])
        // Osso, outro plano e a única série de um tipo continuam sendo citados.
        XCTAssertEqual(missed(all, seen: ["AX Cranio 5.0 H31s"]), ["AX Cranio 1.0 H60s", "Cor 3.0", "Sag 3.0"])
        XCTAssertEqual(missed(["AX 5MM", "AX THIN 0.625MM"], seen: ["AX 5MM"]), [])
    }

    func testAnotherPhaseIsMissed() {
        XCTAssertEqual(missed(["AX ARTERIAL 1.0", "AX TARDIO 1.0"], seen: ["AX ARTERIAL 1.0"]), ["AX TARDIO 1.0"])
    }

    /// Sem o plano, não dá para dizer que é a mesma imagem.
    func testUnknownPlaneIsMissed() {
        XCTAssertEqual(missed(["Cranio 5.0 H31s", "Cranio 1.0 H31s"], seen: ["Cranio 5.0 H31s"]), ["Cranio 1.0 H31s"])
    }

    func testEveryMRSequenceCountsExceptTheCompanionsOfTheSWI() {
        let all = ["Mag_Images", "Pha_Images", "mIP_Images(SW)", "SWI_Images", "t1_se_tra", "t1_se_tra_fs", "t1_mprage_GD_MPR_cor"]
        XCTAssertEqual(missed(all, seen: ["SWI_Images", "t1_se_tra"], modality: "MR"), ["t1_se_tra_fs", "t1_mprage_GD_MPR_cor"])
        XCTAssertEqual(missed(all, seen: ["t1_se_tra", "t1_se_tra_fs", "t1_mprage_GD_MPR_cor"], modality: "MR").count, 4, "nenhuma do SWI foi vista")
    }
}
