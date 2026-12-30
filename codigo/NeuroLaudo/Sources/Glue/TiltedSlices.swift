//  NeuroLaudo — as séries axiais da coluna rolam juntas também de um disco para o outro.
//
//  Na lombar, cada bloco de cortes tem a inclinação do seu disco. O IsiX só leva uma série ao lugar da outra quando os cortes na
//  tela diferem em menos de 0,1 radiano, uns 6 graus: ao passar para o disco seguinte, o T1 ficava parado no anterior.

import Foundation

enum TiltedSlices {
    /// Preferência do IsiX, em radianos, que nenhuma janela dele mostra: até que diferença de inclinação uma série acompanha a outra.
    static let tolerance = "PARALLELPLANETOLERANCE-Sync"
    static let factory: Float = 0.1
    /// Uns 45 graus, o que o IsiX já aceita nas séries sincronizadas à mão. Mais que isso, um coronal acompanharia um axial.
    static let wide = 0.78

    /// Vale enquanto o complemento estiver ativo. Quem escolheu outro valor continua com ele.
    static func follow(in defaults: UserDefaults = .standard) {
        let isOwn = defaults.object(forKey: tolerance) != nil && abs(defaults.float(forKey: tolerance) - factory) > 0.001
        if !isOwn { PassingPreference.set(tolerance, to: wide, in: defaults) }
    }

    static func restore(in defaults: UserDefaults = .standard) { PassingPreference.set(tolerance, to: nil, in: defaults) }
}
