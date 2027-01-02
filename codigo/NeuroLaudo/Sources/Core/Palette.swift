//  NeuroLaudo — os comandos com tecla. A letra é a mesma em todo lugar: N e depois a letra sobre a imagem,
//  ⌃⌥ + letra em qualquer janela do IsiX (inclusive o MPR) e, para as mais usadas, a letra sozinha sobre a imagem.

import Foundation

struct PaletteAction: Equatable, Sendable {
    /// Identificador do comando no IsiX.
    var id: String
    /// Letra minúscula.
    var key: String
    /// Nome nos avisos.
    var title: String
    /// Nome no painel, quando o outro não cabe em meia largura.
    var short: String?
    /// A letra sozinha já vale sobre a imagem.
    var isDirect = false
}

enum Palette {
    static let prefix = "n"

    static let measure = "medir"
    static let findings = "texto-laudo"
    static let technique = "tecnica"
    static let nextSeries = "protocolo-neuro"
    static let comparePrior = "comparar-anterior"
    static let planes = "mpr"
    static let planesKey = "y"
    static let finish = "concluir-exame"
    static let scales = "escalas-visuais"
    static let stenosis = "medida-nascet"
    static let closeOthers = "fechar-outros"
    static let saveArrangement = "guardar-arrumacao"
    static let next = "proximo-exame"
    static let reopen = "voltar-exame"
    static let panel = "painel"
    static let levels = "niveis-coluna"

    /// Na ordem do painel: primeiro o que se usa em todo exame.
    static let actions: [PaletteAction] = [
        PaletteAction(id: measure, key: "g", title: "Medir", isDirect: true),
        PaletteAction(id: findings, key: "f", title: "Copiar as frases", isDirect: true),
        PaletteAction(id: nextSeries, key: "k", title: "Abrir séries que faltam", short: "Séries que faltam", isDirect: true),
        PaletteAction(id: comparePrior, key: "u", title: "Comparar com o último exame", short: "Comparar", isDirect: true),
        // Y são três linhas que se encontram em um ponto.
        PaletteAction(id: planes, key: planesKey, title: "MPR no ponto apontado", short: "MPR", isDirect: true),
        PaletteAction(id: technique, key: "t", title: "Técnica e exame anterior", short: "Técnica e anterior"),
        PaletteAction(id: finish, key: "x", title: "Concluir o exame", short: "Concluir"),
        PaletteAction(id: next, key: "p", title: "Próximo exame da lista", short: "Próximo exame"),
        PaletteAction(id: closeOthers, key: "j", title: "Fechar outros pacientes", isDirect: true),
        PaletteAction(id: reopen, key: "z", title: "Voltar ao exame que estava aberto", short: "Voltar ao exame"),
        PaletteAction(id: "medida-aspects", key: "a", title: "ASPECTS"),
        PaletteAction(id: scales, key: "e", title: "Escalas visuais", short: "Escalas"),
        PaletteAction(id: stenosis, key: "s", title: "Estenose (NASCET)", short: "Estenose"),
        PaletteAction(id: "medida-hematoma", key: "h", title: "Volume de hematoma", short: "Hematoma"),
        PaletteAction(id: "medida-linha-media", key: "m", title: "Linha média"),
        PaletteAction(id: "medida-evans", key: "i", title: "Índice de Evans"),
        PaletteAction(id: "medida-corpo-caloso", key: "c", title: "Corpo caloso"),
        PaletteAction(id: levels, key: "r", title: "Níveis da coluna"),
        PaletteAction(id: "volumetria", key: "v", title: "Volumetria"),
        PaletteAction(id: "lesoes-flair", key: "l", title: "Lesões no FLAIR"),
        PaletteAction(id: saveArrangement, key: "o", title: "Guardar a arrumação das janelas", short: "Guardar arrumação"),
        PaletteAction(id: "texto-laudo-clinica", key: "d", title: "Trocar DF Star / Sabin"),
    ]

    static func action(id: String) -> PaletteAction? { actions.first { $0.id == id } }

    /// As ações sobre o exame inteiro, e não sobre a janela: com o anterior ao lado, valem sempre para o exame atual.
    static let aboutExam: Set<String> = [findings, nextSeries, technique, finish, next, closeOthers, "medida-aspects", scales, saveArrangement]
}

/// Uma tecla apertada sobre a imagem.
struct KeyPress: Equatable, Sendable {
    var characters: String?
    var keyCode: UInt16?
    var control = false
    var option = false
    var command = false
    var shift = false
}

enum KeyAction: Equatable, Sendable {
    /// Não é do complemento: segue para o IsiX.
    case pass
    /// Mostra as letras e espera a próxima tecla.
    case arm
    /// Desiste da espera.
    case disarm
    /// N duas vezes: abre ou fecha o painel fixo.
    case panel
    case run(String)
    /// Janela de TC pelo número.
    case window(Int)
}

/// Decide o que cada tecla faz.
struct KeyRouter: Sendable {
    /// Quanto tempo a próxima letra é esperada depois de N.
    static let armedSeconds: TimeInterval = 5
    /// Códigos dos números da fileira de cima e do teclado numérico, iguais nos teclados ANSI e ABNT2.
    static let digits: [UInt16: Int] = [18: 1, 19: 2, 20: 3, 21: 4, 23: 5, 22: 6, 26: 7, 28: 8, 25: 9,
                                        83: 1, 84: 2, 85: 3, 86: 4, 87: 5, 88: 6, 89: 7, 91: 8, 92: 9]

    /// Os números sem ⌃⌥ escolhem as janelas de neuro na TC.
    var plainDigits = true
    /// Letras que o usuário deu a ferramentas do IsiX: sozinhas, continuam do IsiX.
    var takenByIsiX: Set<String> = []
    private var armedUntil: Date?

    init() {}

    func isArmed(at now: Date) -> Bool { armedUntil.map { now <= $0 } ?? false }

    mutating func disarm() { armedUntil = nil }

    mutating func route(_ press: KeyPress, isCT: Bool, now: Date) -> KeyAction {
        let armed = isArmed(at: now)
        armedUntil = nil
        guard !press.command else { return armed ? .disarm : .pass }
        if let code = press.keyCode, let digit = Self.digits[code], NeuroWindowPresets.preset(forDigit: digit) != nil {
            let withMenuKeys = press.control && press.option
            if withMenuKeys { return .window(digit) }
            if isCT, plainDigits || armed, !press.control, !press.option, !press.shift { return .window(digit) }
        }
        guard !press.control, !press.option, !press.shift, let letter = press.characters?.lowercased() else { return armed ? .disarm : .pass }
        if armed {
            if letter == Palette.prefix { return .panel }
            return Palette.actions.first { $0.key == letter }.map { .run($0.id) } ?? .disarm
        }
        guard !takenByIsiX.contains(letter) else { return .pass }
        if letter == Palette.prefix {
            armedUntil = now.addingTimeInterval(Self.armedSeconds)
            return .arm
        }
        return Palette.actions.first { $0.isDirect && $0.key == letter }.map { .run($0.id) } ?? .pass
    }
}
