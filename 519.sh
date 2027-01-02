cat > "$RAIZ/mac/teste/rato.swift" <<'FIMRATO'
// Mouse e teclado para os testes no servidor Mac, sobre a janela da frente do IsiX.
// Posições em frações da janela (0 a 1); com "@" na frente, em pontos da tela.
//   rato linha x0,y0,x1,y1 ...   arrasta o botão esquerdo
//   rato clique x,y [ctrl|opt|cmd|shift] | duplo x,y | mover x,y
//   rato rolar x,y,linhas,vezes [ctrl|opt|cmd|shift]  roda do mouse
//   rato tecla código [ctrl] [opt] [cmd] [shift]
//   rato janelas | telas | resolucao larguraxaltura
//   rato avista PROGRAMA [janela]   quanto de uma janela de outro programa está à vista, e o que a cobre
import CoreGraphics
import Foundation

let args = Array(CommandLine.arguments.dropFirst())
guard let verbo = args.first else { print("sem comando"); exit(2) }

func janelasDoIsiX() -> [(nome: String, camada: Int, r: CGRect)] {
    let lista = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
    return lista.compactMap { w in
        guard (w[kCGWindowOwnerName as String] as? String) == "IsiX DICOM Viewer", let d = w[kCGWindowBounds as String],
              let r = CGRect(dictionaryRepresentation: d as! CFDictionary) else { return nil }
        return (w[kCGWindowName as String] as? String ?? "-", w[kCGWindowLayer as String] as? Int ?? 0, r)
    }
}

func numeros(_ s: String) -> [Double] { s.replacingOccurrences(of: "@", with: "").split(separator: ",").compactMap { Double($0) } }

// A lista de miniaturas (119 pontos de largura) e a barra de ferramentas não contam como janela de imagem.
let frente = janelasDoIsiX().first { $0.camada == 0 && $0.r.height > 120 && $0.r.width > 200 }

func ponto(_ x: Double, _ y: Double, _ s: String) -> CGPoint {
    if s.hasPrefix("@") { return CGPoint(x: x, y: y) }
    guard let r = frente?.r else { print("sem janela do IsiX"); exit(1) }
    return CGPoint(x: r.minX + x * r.width, y: r.minY + y * r.height)
}

func mouse(_ t: CGEventType, _ p: CGPoint, cliques: Int64 = 1) {
    let e = CGEvent(mouseEventSource: nil, mouseType: t, mouseCursorPosition: p, mouseButton: .left)
    e?.setIntegerValueField(.mouseEventClickState, value: cliques)
    if !modificadores.isEmpty { e?.flags = modificadores }
    e?.post(tap: .cghidEventTap)
    usleep(40000)
}

let teclasModificadoras: [(nome: String, codigo: UInt16, marca: CGEventFlags)] = [
    ("ctrl", 59, CGEventFlags.maskControl), ("opt", 58, .maskAlternate), ("cmd", 55, .maskCommand), ("shift", 56, .maskShift),
].filter { args.contains($0.0) }
let modificadores = teclasModificadoras.reduce(into: CGEventFlags()) { $0.insert($1.marca) }

/// Aperta ou solta de verdade as teclas pedidas: com a roda do mouse, o IsiX não vê as que só vêm marcadas no evento.
func segurar(_ baixo: Bool) {
    for tecla in teclasModificadoras {
        let e = CGEvent(keyboardEventSource: CGEventSource(stateID: .hidSystemState), virtualKey: tecla.codigo, keyDown: baixo)
        if baixo { e?.flags = modificadores }
        e?.post(tap: .cghidEventTap)
        usleep(200000)
    }
}

switch verbo {
case "linha":
    for a in args.dropFirst() {
        let n = numeros(a)
        guard n.count == 4 else { continue }
        let i = ponto(n[0], n[1], a), f = ponto(n[2], n[3], a)
        mouse(.mouseMoved, i); mouse(.leftMouseDown, i)
        for k in 1...12 { let t = Double(k) / 12; mouse(.leftMouseDragged, CGPoint(x: i.x + (f.x - i.x) * t, y: i.y + (f.y - i.y) * t)) }
        mouse(.leftMouseUp, f)
        usleep(300000)
    }
case "clique", "duplo", "mover":
    let a = args.count > 1 ? args[1] : "0.5,0.5", n = numeros(a), p = ponto(n[0], n[1], a)
    mouse(.mouseMoved, p)
    segurar(true)
    if verbo != "mover" { mouse(.leftMouseDown, p); mouse(.leftMouseUp, p) }
    if verbo == "duplo" { mouse(.leftMouseDown, p, cliques: 2); mouse(.leftMouseUp, p, cliques: 2) }
    segurar(false)
case "rolar":
    let a = args[1], n = numeros(a)
    mouse(.mouseMoved, ponto(n[0], n[1], a))
    segurar(true)
    for _ in 0..<Int(n[3]) {
        let e = CGEvent(scrollWheelEvent2Source: nil, units: .line, wheelCount: 1, wheel1: Int32(n[2]), wheel2: 0, wheel3: 0)
        if !modificadores.isEmpty { e?.flags = modificadores }
        e?.post(tap: .cghidEventTap)
        usleep(60000)
    }
    segurar(false)
case "tecla":
    guard args.count > 1, let codigo = UInt16(args[1]) else { exit(2) }
    for baixo in [true, false] {
        let e = CGEvent(keyboardEventSource: nil, virtualKey: codigo, keyDown: baixo)
        e?.flags = modificadores
        e?.post(tap: .cghidEventTap)
        usleep(30000)
    }
case "janelas":
    for j in janelasDoIsiX() { print("\(j.nome) | camada \(j.camada) | \(Int(j.r.minX)),\(Int(j.r.minY)) \(Int(j.r.width))x\(Int(j.r.height))") }
case "avista":
    let programa = args.count > 1 ? args[1] : "TextEdit", nome = args.count > 2 ? args[2] : ""
    let lista = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
    var todas: [(dono: String, nome: String, r: CGRect)] = []
    for w in lista {
        guard let dono = w[kCGWindowOwnerName as String] as? String, let d = w[kCGWindowBounds as String],
              let r = CGRect(dictionaryRepresentation: d as! CFDictionary), (w[kCGWindowAlpha as String] as? Double ?? 1) > 0.05,
              (0..<20).contains(w[kCGWindowLayer as String] as? Int ?? 0) else { continue }
        todas.append((dono, w[kCGWindowName as String] as? String ?? "", r))
    }
    guard let i = todas.firstIndex(where: { $0.dono == programa && $0.nome.contains(nome) && $0.r.width > 200 && $0.r.height > 150 }) else {
        print("sem janela de \(programa) \(nome)"); exit(1)
    }
    var vistos = 0, total = 0, cobertura: [String: Int] = [:]
    for x in stride(from: todas[i].r.minX + 8, to: todas[i].r.maxX, by: 16) {
        for y in stride(from: todas[i].r.minY + 8, to: todas[i].r.maxY, by: 16) {
            total += 1
            let coberta = todas[..<i].first { $0.r.contains(CGPoint(x: x, y: y)) }
            if let coberta { cobertura["\(coberta.dono): \(coberta.nome.prefix(40))", default: 0] += 1 } else { vistos += 1 }
        }
    }
    print("\(vistos * 100 / max(total, 1)) % à vista" + cobertura.map { "; \($0.value * 100 / total) % sob \($0.key)" }.sorted().joined())
case "telas":
    let tela = CGMainDisplayID()
    print("atual: \(CGDisplayPixelsWide(tela))x\(CGDisplayPixelsHigh(tela))")
    var ids = [CGDirectDisplayID](repeating: 0, count: 8), n: UInt32 = 0
    CGGetActiveDisplayList(8, &ids, &n)
    for id in ids.prefix(Int(n)) {
        let r = CGDisplayBounds(id)
        print("tela \(id): \(Int(r.minX)),\(Int(r.minY)) \(Int(r.width))x\(Int(r.height))\(id == tela ? " principal" : "")")
    }
    let modos = CGDisplayCopyAllDisplayModes(tela, nil) as? [CGDisplayMode] ?? []
    print("modos: " + Set(modos.map { "\($0.width)x\($0.height)" }).sorted().joined(separator: " "))
case "resolucao":
    let tela = CGMainDisplayID(), pedida = args.count > 1 ? args[1] : ""
    let modos = CGDisplayCopyAllDisplayModes(tela, nil) as? [CGDisplayMode] ?? []
    guard let m = modos.first(where: { "\($0.width)x\($0.height)" == pedida }) else { print("sem o modo \(pedida)"); exit(1) }
    var c: CGDisplayConfigRef?
    CGBeginDisplayConfiguration(&c)
    CGConfigureDisplayWithDisplayMode(c, tela, m, nil)
    print("troca: \(CGCompleteDisplayConfiguration(c, .permanently).rawValue)")
default:
    print("comando desconhecido: \(verbo)")
    exit(2)
}
FIMRATO
swiftc -O -o "$RUNNER_TEMP/rato2" "$RAIZ/mac/teste/rato.swift" 2>&1 | grep error; mv "$RUNNER_TEMP/rato2" "$RUNNER_TEMP/rato"
CO="control down, option down"; L="$(basename "$BANCO")"
laudo() { osascript -e 'tell application "System Events" to tell process "TextEdit"' -e 'set frontmost to true' -e 'perform action "AXRaise" of window "laudo.txt"' -e 'end tell' >/dev/null; sleep 1.5; }
olhe() { echo "   $1: laudo $(rato avista TextEdit laudo | cut -c1-5); lista $(rato avista "IsiX DICOM Viewer" "$L" | cut -c1-5); foco: $(foco); $(imagens) imagens"; }
anota() { log show --last 4m --style compact --predicate 'subsystem == "app.neurolaudo.isixplugin"' 2>/dev/null | grep -v "^Timestamp" | sed 's/^[0-9-]* //; s/ *[A-Za-z]* *IsiX[^]]*\] / /; s/.app.neurolaudo.isixplugin:plugin. //' | cut -c1-200 > registro.txt; }

abrir PL03261229 6; sleep 8; laudo
frente; sleep 1.5; rato clique @800,420; sleep 1; olhe "a lista, clicada"
laudo; rato clique @3200,500; sleep 2.5; olhe "A. clique na imagem, com a lista ativa antes"
laudo; rato clique @1977,51 shift; sleep 1; olhe "B. Shift + Banco de dados, direto do laudo"; sleep 2.5; olhe "B. depois"
laudo; rato clique @3200,500; sleep 0.3; rato clique @1977,51 shift; sleep 1; olhe "C. imagem e, logo depois, Shift + Banco de dados"; sleep 2.5; olhe "C. depois"
laudo; rato clique @3200,500; sleep 0.3; rato clique @1977,51; sleep 2.5; olhe "D. imagem e, logo depois, Banco de dados"; sleep 2.5; olhe "D. depois"
anota
