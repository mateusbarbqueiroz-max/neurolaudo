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

    /// Com um aviso do IsiX à espera de resposta nada se abre, e ele pode estar atrás do Laudite: a tecla diz o motivo.
    func testWithAnIsiXAlertWaitingTheKeySaysWhy() throws {
        try onMain { h in
            let press = try self.turnOn(h)
            h.addViewer(modality: "MR", study: "study-1", series: "s1-flair")
            let opened = h.context.stubDatabase.stubOpened, asked = h.desk.requests, shown = h.presenter.shown.count
            h.desk.isAskingUser = true
            press(40)
            XCTAssertEqual(h.context.stubDatabase.stubOpened, opened)
            XCTAssertEqual(h.desk.requests, asked)
            XCTAssertEqual(h.presenter.shown.count, shown + 1)
            XCTAssertEqual(h.presenter.shown.last?.style, .problem)
            XCTAssertEqual(h.presenter.shown.last?.text, "Há um aviso do IsiX na tela. Responda a ele e aperte a tecla de novo.")
            XCTAssertEqual(h.presenter.shown.last?.stays, false)
            h.desk.isAskingUser = false
            press(40)
            XCTAssertNotEqual(h.context.stubDatabase.stubOpened, opened, "depois da resposta, a tecla vale")
        }
    }

    /// Com um exame à espera da mesma resposta, a tecla não troca o aviso que fica por um que some.
    func testWithAnExamWaitingTheKeyKeepsTheNotice() throws {
        try onMain { h in
            let press = try self.turnOn(h)
            h.loadStudies()
            h.desk.isAskingUser = true
            h.context.stubEmit(h.arrival([("study-1", "s1-flair")]), kind: .imagesAdded)
            press(40)
            XCTAssertEqual(h.presenter.shown.last?.text, "Há um aviso do IsiX na tela. O exame abre depois que você responder.")
            XCTAssertEqual(h.presenter.shown.last?.stays, true)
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
