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
swiftc -O -o "$RUNNER_TEMP/rato2" "$RAIZ/mac/teste/rato.swift" 2>&1 | grep error; mv "$RUNNER_TEMP/rato2" "$RUNNER_TEMP/rato"; echo "rato: $RATO"
export APP RATO RAIZ BANCO RUNNER_TEMP; export SAIDA="$PWD"
cat > "$RAIZ/mac/teste/p1.sh" <<'FIMUM'
#!/bin/bash
# Dois monitores, com imagens nos dois: uma etapa de isix.yml. Os servidores do GitHub só têm uma tela; a segunda é virtual (tela.m).
# Precisa de APP, RATO e RUNNER_TEMP, e dos exames sintéticos rm-encefalo e rm-encefalo-anterior em $RUNNER_TEMP/monitores e
# rm-lombar-curva em $RUNNER_TEMP/retina.
aqui="$(cd "$(dirname "$0")" && pwd)"
RAIZ="${RAIZ:-$(cd "$aqui/../.." && pwd)}"
BANCO="${BANCO:-$RUNNER_TEMP/banco}"
source "$aqui/ui.sh"
source "$aqui/passos.sh"
CO="control down, option down"

fechar_isix
telas="$(segunda_tela 2560 1440)"; echo "$telas"
if [[ "$telas" != "tela virtual"* ]]; then
  echo "::warning::este Mac não aceitou a segunda tela: o uso com dois monitores não foi conferido"
  echo "SEM VER dois monitores: este Mac não aceitou a segunda tela" | tee -a "${SAIDA:-.}/conferencias.txt"
  exit 0
fi
BORDA=$(rato telas | sed -n 's/^tela .*: 0,0 \([0-9]*\)x.*principal.*/\1/p' | head -1)

# Ajustes… > Janelas e telas: as imagens em todos os monitores. De fábrica, o da lista de exames fica sem elas.
ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/Info.plist")"
defaults write "$ID" NonViewerScreenIdentities -dict
defaults write "$ID" NonViewerScreens -array
defaults write "$ID" ReserveScreenForDB -bool NO
defaults write "$ID" NeuroLaudoTeclasNoLaudo -bool YES

# Das janelas de `lugares`, só as da segunda tela.
na_segunda() { awk -F ' [|] ' -v borda="$BORDA" '{ split($3, p, ","); if (p[1] + 0 >= borda) print }'; }
iguais() { local agora; agora="$(lugares)"; echo "$agora"; [ "$agora" = "$1" ]; }
# Há janelas nas duas telas, e nenhuma cobre outra? repartidas QUANTAS
repartidas() {
  local l n na2 c; l="$(lugares)"; echo "$l"; n=$(grep -c . <<< "$l"); na2=$(na_segunda <<< "$l" | grep -c .); c=$(cobertas <<< "$l")
  echo "$n janelas: $((n - na2)) na primeira tela, $na2 na segunda; $c cobertas"
  [ "$n" = "$1" ] && [ "$na2" -gt 0 ] && [ "$n" -gt "$na2" ] && [ "$c" = 0 ]
}
# O par está lado a lado na primeira tela, do mesmo tamanho, e as janelas da segunda não saíram do lugar?
par_ao_lado() {
  local a b; a="$(janela t2_tirm)"; b="$(janela "Ax T2 FLAIR")"; echo "atual: $a; anterior: $b"
  [ "$(lugares | na_segunda)" = "$(na_segunda <<< "$1")" ] || return 1
  awk -v borda="$BORDA" '{ d = $5 - $1 - $3; exit !(NF == 8 && $5 < borda && d * d < 100 && $2 == $6 && $4 == $8 && ($3 - $7) ^ 2 < 100) }' <<< "$a $b"
}
# A série está ativa no IsiX? Com outro programa na frente nenhuma está: vale a primeira da ordem.
esta_ativa() {
  local nome; nome="$(/usr/bin/osascript -e 'tell application "System Events" to tell process "IsiX DICOM Viewer" to get name of (value of attribute "AXFocusedWindow")' 2>&1)"
  echo "ativa: $nome"; [[ "$nome" == "$1"* ]]
}
primeira() { local nome; nome="$(rato janelas | grep "| camada 0 |" | grep -v "^ |" | head -1)"; echo "na frente: $nome"; [[ "$nome" == "$1"* ]]; }
# O laudo (um texto do TextEdit) na frente, e a página do PACS, se houver, também à vista.
laudo() {
  osascript -e 'tell application "System Events" to tell process "TextEdit"' -e 'set frontmost to true' \
    -e 'if exists window "pacs.txt" then perform action "AXRaise" of window "pacs.txt"' \
    -e 'perform action "AXRaise" of window "laudo.txt"' -e 'end tell' >/dev/null
  sleep 1.5
}
# Põe um texto neste lugar: texto JANELA X Y LARGURA ALTURA.
texto() {
  osascript -e 'tell application "System Events" to tell process "TextEdit"' -e "set position of window \"$1\" to {$2, $3}" \
    -e "set size of window \"$1\" to {$4, $5}" -e 'end tell' >/dev/null
}
laudo_a_vista() { local a; a="$(rato avista TextEdit laudo)"; echo "laudo: $a"; [[ "$a" == "100 %"* ]]; }
laudo_coberto() { ! laudo_a_vista; }
# Espera a janela de uma série aparecer, e as outras pararem.
espera() { local i; for i in $(seq 1 30); do [ -n "$(janela "$1")" ] && break; sleep 0.5; done; sleep 4; }

abrir_isix
sleep 2
fechar

abrir PL03261229 6
# O macOS só avisa que o monitor ativo mudou segundos depois; antes do conserto, era aí que a outra janela tomava a vez.
sleep 5
screencapture -x "$SAIDA/12-dois-monitores-1.png" "$SAIDA/12-dois-monitores-2.png" || echo "captura falhou"
conferir "dois monitores: o exame abre repartido entre os dois" repartidas 7
conferir "dois monitores: a primeira série fica ativa" esta_ativa t2_tirm
ANTES="$(lugares)"

sete 32 "$CO"; espera "Ax T2 FLAIR"
screencapture -x "$SAIDA/12a-comparacao-1.png" "$SAIDA/12a-comparacao-2.png" || echo "captura falhou"
conferir "dois monitores: U põe os dois exames lado a lado, sem mexer no outro monitor" par_ao_lado "$ANTES"
conferir "dois monitores: a série atual fica ativa ao lado da anterior" esta_ativa t2_tirm
sete 32 "$CO"; sleep 8
conferir "dois monitores: U de novo devolve cada janela ao lugar" iguais "$ANTES"
conferir "dois monitores: a série que se lia continua ativa" esta_ativa t2_tirm

echo "Laudo de teste" > "$RUNNER_TEMP/laudo.txt"
open -a TextEdit "$RUNNER_TEMP/laudo.txt"; sleep 3
sete 32 "$CO"; espera "Ax T2 FLAIR"
sete 32 "$CO"; sleep 8
conferir "com o laudo na frente, a série que se lia continua valendo" primeira t2_tirm
conferir "com o laudo na frente, U devolve cada janela ao lugar" iguais "$ANTES"
conferir "com o laudo na frente, o cursor continua nele" test "$(foco)" = TextEdit
# O laudo por cima das imagens da primeira tela: um clique só muda a tela em que foi dado.
texto laudo.txt $((BORDA / 2)) 150 $((BORDA / 2 - 20)) 500
laudo; rato clique "$(lugares | na_segunda | head -1 | awk -F ' [|] ' '{ split($3, p, /[, x]/); printf "@%d,%d", p[1] + p[3] / 2, p[2] + p[4] / 2 }')"; sleep 2.5
conferir "imagens nos dois monitores: o clique em um deles não cobre o laudo no outro" laudo_a_vista
rato clique "@$((BORDA / 4)),400"; sleep 2.5
conferir "imagens nos dois monitores: o clique no monitor do laudo mostra as imagens dali" laudo_coberto
frente

FIMUM
bash "$RAIZ/mac/teste/p1.sh" 2>&1 | tail -60
registro 3m | tail -8
