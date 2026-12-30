//  NeuroLaudo — abrir várias séries sem que o IsiX rearrume as janelas a cada uma.
//
//  O IsiX arruma todas as janelas de novo a cada série que abre, com uma animação de 0,4 s que trava a tela em qualquer Mac:
//  em um exame de sete séries, quase três segundos parados. Quem abre as séries arruma as janelas uma vez, no fim.

import Foundation

enum QuickWindows {
    /// Preferências do IsiX: arrumar as janelas a cada mudança, e deslizá-las até o lugar.
    static let tiling = "AUTOTILING", sliding = "NSWindowsSetFrameAnimate"

    /// Roda `body` com estas preferências desligadas.
    static func without<T>(_ keys: [String], in defaults: UserDefaults = .standard, _ body: () throws -> T) rethrows -> T {
        let before = keys.map { ($0, PassingPreference.set($0, to: false, in: defaults)) }
        defer { for (key, value) in before { PassingPreference.set(key, to: value, in: defaults) } }
        return try body()
    }

    /// As janelas aparecem já no lugar, enquanto o complemento estiver ativo.
    static func stopSliding(in defaults: UserDefaults = .standard) { PassingPreference.set(sliding, to: false, in: defaults) }
    static func resumeSliding(in defaults: UserDefaults = .standard) { PassingPreference.set(sliding, to: nil, in: defaults) }
}

/// Preferências do IsiX trocadas só na memória deste programa: nada é gravado, e o que o usuário escolheu continua lá.
enum PassingPreference {
    /// O valor que vale só nesta execução, acima do gravado. Devolve o que havia.
    @discardableResult
    static func set(_ key: String, to value: Any?, in defaults: UserDefaults) -> Any? {
        var domain = defaults.volatileDomain(forName: UserDefaults.argumentDomain)
        let before = domain[key]
        domain[key] = value
        #if !canImport(ObjectiveC)
        // Em Linux (testes), o Foundation junta o que recebe ao que havia, em vez de pôr no lugar.
        defaults.removeVolatileDomain(forName: UserDefaults.argumentDomain)
        #endif
        defaults.setVolatileDomain(domain, forName: UserDefaults.argumentDomain)
        return before
    }
}
