import XCTest
import IsiXPluginKit
@testable import NeuroLaudo

/// Na lombar, cada bloco do axial tem a inclinação do seu disco. O IsiX largava a outra série para trás a cada mudança de bloco.
final class TiltedSlicesTests: XCTestCase {
    private func defaults(_ body: (UserDefaults, String) throws -> Void) throws {
        let name = "neurolaudo-inclinados-\(UUID().uuidString)"
        let own = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { UserDefaults.standard.removePersistentDomain(forName: name) }
        try body(own, name)
    }

    private func degrees(_ own: UserDefaults) -> Double { Double(own.float(forKey: TiltedSlices.tolerance)) * 180 / .pi }

    func testSeriesStayTogetherFromDiscToDisc() throws {
        try defaults { own, name in
            // O IsiX registra o valor como texto.
            own.register(defaults: [TiltedSlices.tolerance: "0.1"])
            TiltedSlices.follow(in: own)
            // De L1-L2 a L5-S1 a inclinação muda uns 40 graus; um coronal fica a mais de 45 e não acompanha o axial.
            XCTAssertGreaterThan(degrees(own), 40)
            XCTAssertLessThan(degrees(own), 45)
            XCTAssertNil(own.persistentDomain(forName: name)?[TiltedSlices.tolerance])
            TiltedSlices.restore(in: own)
            XCTAssertEqual(own.float(forKey: TiltedSlices.tolerance), 0.1, accuracy: 0.001)
        }
    }

    /// Quem escolheu outro valor continua com ele.
    func testChosenValueIsKept() throws {
        try defaults { own, _ in
            own.register(defaults: [TiltedSlices.tolerance: "0.1"])
            own.set(0.3, forKey: TiltedSlices.tolerance)
            TiltedSlices.follow(in: own)
            XCTAssertEqual(own.float(forKey: TiltedSlices.tolerance), 0.3, accuracy: 0.001)
        }
    }

    func testThePluginTurnsItOnAndOff() throws {
        try MainActor.assumeIsolated {
            let h = try Harness()
            XCTAssertGreaterThan(degrees(.standard), 40)
            h.plugin.deactivate()
            XCTAssertLessThan(degrees(.standard), 10)
        }
    }
}
