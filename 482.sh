# Dois monitores como o IsiX vem de fábrica: lista (e laudo) no 1, imagens no 2.
cat > "$RUNNER_TEMP/ordem.swift" <<'EOF'
import Cocoa
typealias J = (dono: String, nome: String, camada: Int, r: CGRect)
func todas() -> [J] {
    let lista = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
    var saida: [J] = []
    for w in lista {
        guard let dono = w[kCGWindowOwnerName as String] as? String, let b = w[kCGWindowBounds as String] as? NSDictionary,
              let r = CGRect(dictionaryRepresentation: b), (w[kCGWindowAlpha as String] as? Double ?? 1) > 0.05 else { continue }
        saida.append((dono, w[kCGWindowName as String] as? String ?? "", w[kCGWindowLayer as String] as? Int ?? 0, r))
    }
    return saida
}
let a = Array(CommandLine.arguments.dropFirst())
if a.first == "avista", a.count > 1 {
    let j = todas().filter { $0.camada >= 0 && $0.camada < 20 }
    guard let i = j.firstIndex(where: { $0.dono == a[1] && $0.camada == 0 && $0.r.width > 200 && $0.r.height > 150 }) else { print("sem janela de \(a[1])"); exit(1) }
    var vistos = 0, total = 0, quem: [String: Int] = [:]
    for x in stride(from: j[i].r.minX + 8, to: j[i].r.maxX, by: 16) { for y in stride(from: j[i].r.minY + 8, to: j[i].r.maxY, by: 16) {
        total += 1
        let p = CGPoint(x: x, y: y)
        if let c = j[..<i].first(where: { $0.r.contains(p) }) { quem["\(c.dono): \(c.nome.prefix(40))", default: 0] += 1 } else { vistos += 1 }
    } }
    print("\(a[1]): \(vistos * 100 / max(total, 1)) % à vista" + quem.map { "; \($0.value * 100 / total) % sob \($0.key)" }.joined())
} else {
    for w in todas() where w.camada >= 0 && w.camada < 20 { print("\(w.dono) | \(w.nome.prefix(60)) | camada \(w.camada) | \(Int(w.r.minX)),\(Int(w.r.minY)) \(Int(w.r.width))x\(Int(w.r.height))") }
}
EOF
swiftc -O -o "$RUNNER_TEMP/ordem" "$RUNNER_TEMP/ordem.swift" 2>&1 | grep error
fechar_isix
segunda_tela 2560 1440
ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/Info.plist")"; echo "ID=$ID"
defaults write "$ID" NeuroLaudoTeclasNoLaudo -bool YES
abrir_isix
sleep 3
"$RUNNER_TEMP/ordem"
