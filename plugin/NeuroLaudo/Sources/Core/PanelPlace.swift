//  NeuroLaudo — onde os painéis abrem.

import Foundation

/// O lugar em que o usuário deixou um painel, guardado para cada conjunto de monitores: no hospital ele fica ao lado das imagens, e em casa há
/// uma tela só. O macOS também guarda a posição das janelas, mas ao abrir o IsiX de novo leva para o monitor principal, por cima do
/// laudo, as que estavam no outro.
enum PanelPlace {
    static func key(_ name: String, screens: [CGRect]) -> String {
        ([name] + screens.map { "\(Int($0.minX)),\(Int($0.minY)),\(Int($0.width))x\(Int($0.height))" }.sorted()).joined(separator: " ")
    }

    /// O canto de cima, à esquerda, com o painel dentro da área útil (`areas`) do monitor; `nil` sem lugar guardado, ou se ali não há mais tela.
    static func top(saved: [Double]?, size: CGSize, areas: [CGRect]) -> CGPoint? {
        guard let saved, saved.count == 2 else { return nil }
        let frame = CGRect(x: saved[0], y: saved[1] - size.height, width: size.width, height: size.height)
        guard let screen = ScreenOrder.screen(of: frame, among: areas) else { return nil }
        let area = areas[screen]
        return CGPoint(x: max(area.minX, min(frame.minX, area.maxX - size.width)),
                       y: min(area.maxY, max(frame.maxY, area.minY + size.height)))
    }
}
