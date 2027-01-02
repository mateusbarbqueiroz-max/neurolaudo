import XCTest
@testable import NeuroLaudo

final class PaletteTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 0)

    private func key(_ text: String, code: UInt16 = 0, control: Bool = false, option: Bool = false, command: Bool = false,
                     shift: Bool = false) -> KeyPress {
        KeyPress(characters: text, keyCode: code, control: control, option: option, command: command, shift: shift)
    }

    func testEveryActionHasItsOwnLetter() {
        XCTAssertEqual(Set(Palette.actions.map(\.key)).count, Palette.actions.count)
        XCTAssertEqual(Set(Palette.actions.map(\.id)).count, Palette.actions.count)
        // N abre a paleta: nenhuma ação pode usar a letra.
        XCTAssertFalse(Palette.actions.contains { $0.key == Palette.prefix })
    }

    /// As letras diretas são só as que o IsiX deixa livres de fábrica.
    func testDirectLettersAreFreeInIsiX() {
        // Y escolhe a cruz do MPR ortogonal, que não faz nada sobre uma série: o painel do IsiX diz se o usuário a deu a outra coisa.
        let free: Set<String> = ["f", "g", "j", "k", "n", "u", "y"]
        XCTAssertTrue(free.contains(Palette.prefix))
        for action in Palette.actions where action.isDirect { XCTAssertTrue(free.contains(action.key), action.key) }
    }

    func testDirectLetterRunsAtOnce() {
        var router = KeyRouter()
        XCTAssertEqual(router.route(key("g"), isCT: false, now: t0), .run(Palette.measure))
        XCTAssertEqual(router.route(key("G", shift: true), isCT: false, now: t0), .pass, "com Shift a tecla é do IsiX")
        XCTAssertEqual(router.route(key("m"), isCT: false, now: t0), .pass)
        XCTAssertEqual(router.route(key("g", command: true), isCT: false, now: t0), .pass)
        XCTAssertEqual(router.route(key("g", control: true, option: true), isCT: false, now: t0), .pass, "⌃⌥ + letra é do menu")
    }

    func testPrefixThenLetter() {
        var router = KeyRouter()
        XCTAssertEqual(router.route(key("n"), isCT: false, now: t0), .arm)
        XCTAssertTrue(router.isArmed(at: t0))
        // T é uma ferramenta do IsiX; depois de N, é do NeuroLaudo.
        XCTAssertEqual(router.route(key("t"), isCT: false, now: t0.addingTimeInterval(1)), .run(Palette.technique))
        XCTAssertFalse(router.isArmed(at: t0.addingTimeInterval(1)))
        XCTAssertEqual(router.route(key("t"), isCT: false, now: t0.addingTimeInterval(2)), .pass)
    }

    func testPrefixExpiresAndCanBeCancelled() {
        var router = KeyRouter()
        _ = router.route(key("n"), isCT: false, now: t0)
        XCTAssertEqual(router.route(key("t"), isCT: false, now: t0.addingTimeInterval(KeyRouter.armedSeconds + 1)), .pass)
        _ = router.route(key("n"), isCT: false, now: t0)
        XCTAssertEqual(router.route(key("n"), isCT: false, now: t0), .panel, "N duas vezes: painel")
        _ = router.route(key("n"), isCT: false, now: t0)
        XCTAssertEqual(router.route(key("\u{1B}", code: 53), isCT: false, now: t0), .disarm)
        // Uma letra sem ação não vai para o IsiX por engano: só desarma.
        _ = router.route(key("n"), isCT: false, now: t0)
        XCTAssertEqual(router.route(key("b"), isCT: false, now: t0), .disarm)
        XCTAssertEqual(router.route(key("b"), isCT: false, now: t0), .pass)
    }

    func testWindowsOnCTOnly() {
        var router = KeyRouter()
        XCTAssertEqual(router.route(key("2", code: 19), isCT: true, now: t0), .window(2))
        XCTAssertEqual(router.route(key("2", code: 19), isCT: false, now: t0), .pass)
        XCTAssertEqual(router.route(key("9", code: 25), isCT: true, now: t0), .pass, "só há seis janelas")
        // Teclado numérico: outro código, mesmo número.
        XCTAssertEqual(router.route(key("2", code: 84), isCT: true, now: t0), .window(2))
        // ⌃⌥ + número continua valendo, mesmo com a opção desligada.
        router.plainDigits = false
        XCTAssertEqual(router.route(key("2", code: 19), isCT: true, now: t0), .pass)
        XCTAssertEqual(router.route(key("™", code: 19, control: true, option: true), isCT: true, now: t0), .window(2))
    }

    /// Uma tecla que o usuário deu a uma ferramenta do IsiX continua do IsiX.
    func testKeysTheUserAssignedInIsiXAreRespected() {
        var router = KeyRouter()
        router.takenByIsiX = ["g"]
        XCTAssertEqual(router.route(key("g"), isCT: false, now: t0), .pass)
        XCTAssertEqual(router.route(key("n"), isCT: false, now: t0), .arm)
        XCTAssertEqual(router.route(key("g"), isCT: false, now: t0), .run(Palette.measure), "pela paleta funciona sempre")
        router.takenByIsiX = ["n"]
        XCTAssertEqual(router.route(key("n"), isCT: false, now: t0), .pass)
    }
}
