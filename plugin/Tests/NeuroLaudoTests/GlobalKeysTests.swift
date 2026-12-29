import XCTest
import IsiXPluginKit
@testable import NeuroLaudo

/// As teclas ⌃⌥ com o cursor no programa do laudo, sem clicar na imagem.
final class GlobalKeysTests: XCTestCase {
    private typealias Command = NeuroLaudoPlugin.Command

    private func onMain(_ body: @MainActor (Harness) throws -> Void) throws {
        try MainActor.assumeIsolated {
            let h = try Harness()
            h.loadStudies()
            h.settings.set(false, forKey: AutoOpen.settingsKey)
            try body(h)
        }
    }

    @MainActor private func turnOn(_ h: Harness) throws -> @MainActor @Sendable (UInt16) -> Void {
        h.plugin.toggleOption(NeuroLaudoPlugin.globalKeysOption, window: nil)
        return try XCTUnwrap(h.desk.globalKeys)
    }

    func testEveryCommandHasTheSameLetterAsInIsiX() {
        let commands = GlobalKeys.commands
        XCTAssertEqual(commands.count, Palette.actions.count + 1 + NeuroWindowPresets.ct.count, "nenhuma tecla repetida")
        XCTAssertEqual(commands[32], Palette.comparePrior, "U")
        XCTAssertEqual(commands[7], Palette.finish, "X")
        XCTAssertEqual(commands[45], Command.panel, "N")
        XCTAssertEqual(commands[21], "janela-osso", "4")
    }

    /// ⌃⌥ e uma letra podem já ser de outro programa: só com a escolha do usuário.
    func testTheyComeTurnedOffAndTheChoiceIsKept() throws {
        try onMain { h in
        XCTAssertNil(h.desk.globalKeys)
        XCTAssertEqual(h.plugin.panelState().options.first { $0.id == NeuroLaudoPlugin.globalKeysOption }?.isOn, false)
        _ = try self.turnOn(h)
        XCTAssertEqual(h.plugin.panelState().options.first { $0.id == NeuroLaudoPlugin.globalKeysOption }?.isOn, true)
        h.plugin.deactivate()
        XCTAssertNil(h.desk.globalKeys, "sem o complemento, as teclas voltam a ser dos outros programas")
        h.plugin.presenter = h.presenter
        h.plugin.desk = h.desk
        try h.plugin.activate(with: IsiXPluginContext())
        XCTAssertNotNil(h.desk.globalKeys, "ligadas de novo na próxima vez que o IsiX abre")
        h.plugin.toggleOption(NeuroLaudoPlugin.globalKeysOption, window: nil)
        XCTAssertNil(h.desk.globalKeys)
        }
    }

    func testTheyActOnTheExamOnScreen() throws {
        try onMain { h in
        let press = try self.turnOn(h)
        _ = try h.context.stubDatabase.openViewer(forSeries: "s1-flair")
        press(17)
        XCTAssertEqual(h.presenter.copied.count, 1, "T copia a técnica")
        XCTAssertEqual(h.presenter.shown.last?.title, "Técnica e exame anterior")
        press(12)
        XCTAssertEqual(h.presenter.copied.count, 1, "Q não é de ninguém")
        }
    }
}
