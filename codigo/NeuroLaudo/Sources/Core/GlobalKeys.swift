//  NeuroLaudo — as teclas que valem com outro programa na frente, o do laudo: ⌃⌥ e a mesma letra ou número de sempre.

enum GlobalKeys {
    /// Código da tecla → comando. Os códigos são os mesmos nos teclados ANSI e ABNT2.
    static let commands: [UInt16: String] = {
        let byKey = Dictionary(uniqueKeysWithValues: Palette.actions.map { ($0.key, $0.id) } + [(Palette.prefix, Palette.panel)])
        let letters = codes.compactMap { code, key in byKey[key].map { (code, $0) } }
        // A fileira de cima: o teclado numérico tem outros códigos.
        let digits = KeyRouter.digits.filter { $0.key < 50 }.compactMap { code, digit in
            NeuroWindowPresets.preset(forDigit: digit).map { (code, $0.id) }
        }
        return Dictionary(uniqueKeysWithValues: letters + digits)
    }()

    private static let codes: [UInt16: String] = [
        0: "a", 1: "s", 2: "d", 3: "f", 4: "h", 5: "g", 6: "z", 7: "x", 8: "c", 9: "v", 11: "b", 12: "q", 13: "w", 14: "e", 15: "r", 16: "y",
        17: "t", 31: "o", 32: "u", 34: "i", 35: "p", 37: "l", 38: "j", 40: "k", 45: "n", 46: "m",
    ]
}
