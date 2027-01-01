//  NeuroLaudo — os textos por cima da imagem: o nível do corte, os nomes dos discos e a instrução. Só compila em macOS.

#if canImport(AppKit)
import AppKit
import IsiXPluginKit

/// Escreve sempre em pé e do mesmo tamanho na tela, com qualquer zoom, rotação ou espelhamento da imagem.
@MainActor struct ImageLabelPainter {
    private let canvas: CGContext
    /// Dos pixels da imagem para os da janela.
    private let toWindow: CGAffineTransform
    /// Quantos pixels da janela tem um ponto da tela.
    private let scale: CGFloat

    init(canvas: CGContext, pointSize: Double?) {
        self.canvas = canvas
        toWindow = canvas.ctm
        scale = pointSize.map { hypot(canvas.ctm.a, canvas.ctm.b) * CGFloat($0) }
            ?? AppKitDesk.reconstructionScale(drawing: Self.area(of: canvas, toWindow).size) ?? 1
    }

    /// O desenho inteiro, em pixels da janela.
    private static func area(of canvas: CGContext, _ toWindow: CGAffineTransform) -> CGRect {
        guard toWindow.a * toWindow.d - toWindow.b * toWindow.c != 0 else { return .zero }
        canvas.saveGState()
        defer { canvas.restoreGState() }
        canvas.concatenate(toWindow.inverted())
        return canvas.boundingBoxOfClipPath
    }

    func draw(_ labels: [ImageLabel]) {
        guard toWindow.a * toWindow.d - toWindow.b * toWindow.c != 0, scale > 0 else { return }
        canvas.saveGState()
        canvas.concatenate(toWindow.inverted())
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: canvas, flipped: false)
        defer {
            NSGraphicsContext.restoreGraphicsState()
            canvas.restoreGState()
        }
        let area = canvas.boundingBoxOfClipPath
        for label in labels {
            let text = Self.text(label, scale: scale), size = text.size()
            let margin = (label.style == .level ? 9 : 5) * scale, height = size.height + (label.style == .disc ? 1 : 5) * scale
            var box = CGRect(x: 0, y: 0, width: size.width + 2 * margin, height: height)
            switch label.place {
            case .top:
                // Abaixo da letra de orientação do IsiX e, no MPR, ao lado da linha do eixo.
                box.origin = CGPoint(x: area.midX - box.width / 2, y: area.maxY - 34 * scale - box.height)
                if let line = label.axes.map({ point($0).x }), line > box.minX - 6 * scale, line < box.maxX + 6 * scale {
                    let right = line + 10 * scale
                    box.origin.x = right + box.width < area.maxX ? right : line - 10 * scale - box.width
                }
            case .beside(let disc, let place):
                let disc = point(disc), place = point(place), step = place.x - disc.x
                guard area.contains(disc) else { continue }
                // O lado do texto que fica junto da coluna depende de como a imagem está virada.
                let share: CGFloat = abs(step) < abs(place.y - disc.y) ? 0.5 : (step < 0 ? 1 : 0)
                box.origin = CGPoint(x: min(max(place.x - share * box.width, area.minX + 2 * scale), area.maxX - box.width - 2 * scale),
                                     y: place.y - box.height / 2)
                if label.showsDot { dot(at: disc) }
            }
            NSColor(white: 0, alpha: 0.6).setFill()
            NSBezierPath(roundedRect: box, xRadius: 5 * scale, yRadius: 5 * scale).fill()
            text.draw(with: CGRect(x: box.minX, y: box.midY - size.height / 2, width: box.width, height: size.height), options: .usesLineFragmentOrigin)
        }
    }

    private func point(_ pixel: IsiXPixelPoint) -> CGPoint { CGPoint(x: pixel.x, y: pixel.y).applying(toWindow) }

    private func dot(at center: CGPoint) {
        let dot = NSBezierPath(ovalIn: CGRect(x: center.x - 3.5 * scale, y: center.y - 3.5 * scale, width: 7 * scale, height: 7 * scale))
        Self.discColor.setFill()
        dot.fill()
        NSColor.black.setStroke()
        dot.lineWidth = scale
        dot.stroke()
    }

    private static let discColor = NSColor(calibratedRed: 1, green: 0.86, blue: 0.3, alpha: 1)

    private static func text(_ label: ImageLabel, scale: CGFloat) -> NSAttributedString {
        let font: NSFont, color: NSColor
        switch label.style {
        case .level: (font, color) = (.systemFont(ofSize: 20 * scale, weight: .bold), .white)
        case .disc: (font, color) = (.systemFont(ofSize: 12 * scale, weight: .semibold), discColor)
        case .hint: (font, color) = (.systemFont(ofSize: 13 * scale, weight: .medium), .white)
        }
        let centered = NSMutableParagraphStyle()
        centered.alignment = .center
        return NSAttributedString(string: label.text, attributes: [.font: font, .foregroundColor: color, .paragraphStyle: centered])
    }
}
#endif
