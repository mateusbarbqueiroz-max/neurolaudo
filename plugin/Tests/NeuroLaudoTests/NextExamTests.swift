import XCTest
@testable import NeuroLaudo

/// Por onde a lista de exames é percorrida para achar o próximo por laudar, e que exame é só o antigo de alguém.
final class NextExamTests: XCTestCase {
    func testTheListIsReadDownwardsAndThenFromTheTop() {
        XCTAssertEqual(ListOrder.rows(after: 2, count: 5), [3, 4, 0, 1])
        XCTAssertEqual(ListOrder.rows(after: 4, count: 5), [0, 1, 2, 3], "depois da última, a primeira")
        XCTAssertEqual(ListOrder.rows(after: 0, count: 1), [], "só há o exame concluído")
        XCTAssertEqual(ListOrder.rows(after: nil, count: 3), [0, 1, 2], "o exame não está na lista, filtrada por um álbum")
        XCTAssertEqual(ListOrder.rows(after: 7, count: 3), [0, 1, 2])
        XCTAssertEqual(ListOrder.rows(after: nil, count: 0), [])
    }

    /// Numa lista de anos, o próximo está perto ou não está: não vale perguntar por milhares de exames.
    func testOnlyTheNearestRowsOfALongListAreRead() {
        let rows = ListOrder.rows(after: 3_000, count: 9_000)
        XCTAssertEqual(rows.count, 2 * ListOrder.reach)
        XCTAssertEqual(rows.first, 3_001)
        XCTAssertEqual(rows[ListOrder.reach], 0)
    }

    private func exam(_ uid: String, hour: Double) -> StudyInfo {
        StudyInfo(uid: uid, date: Date(timeIntervalSince1970: hour * 3_600), modalities: ["CT"], description: "TC CRANIO")
    }

    func testAnExamIsOldWhenThePatientHasOneFromAnotherShift() {
        let night = exam("noite", hour: 23.8), after = exam("depois", hour: 24.2), next = exam("outro dia", hour: 48)
        XCTAssertFalse(PriorStudies.isOld(night, among: [night, after]), "a TC das 23:48 e a angio-TC das 0:12 são dois laudos")
        XCTAssertTrue(PriorStudies.isOld(night, among: [night, after, next]))
        XCTAssertFalse(PriorStudies.isOld(next, among: [night, after, next]))
        XCTAssertFalse(PriorStudies.isOld(night, among: []))
        var undated = next
        undated.date = nil
        XCTAssertFalse(PriorStudies.isOld(night, among: [undated]), "sem data não dá para dizer")
        XCTAssertFalse(PriorStudies.isOld(undated, among: [night]))
    }
}
