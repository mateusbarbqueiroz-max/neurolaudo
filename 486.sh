# Vigia: quanto do laudo está à vista, a cada ~4 ms, e por quanto tempo.
cat > "$RUNNER_TEMP/vigia.swift" <<'EOF'
import Cocoa
// vigia DONO SEGUNDOS: as mudanças na parte à vista da maior janela do programa
let dono = CommandLine.arguments[1], fim = Date().addingTimeInterval(Double(CommandLine.arguments[2])!)
func avista() -> Int {
    let lista = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
    var antes: [CGRect] = []
    for w in lista {
        guard let c = w[kCGWindowLayer as String] as? Int, c >= 0, c < 20, let b = w[kCGWindowBounds as String] as? NSDictionary, let r = CGRect(dictionaryRepresentation: b) else { continue }
        if (w[kCGWindowOwnerName as String] as? String) == dono, r.width > 300, r.height > 200 {
            var v = 0, t = 0
            for x in stride(from: r.minX + 20, to: r.maxX, by: 60) { for y in stride(from: r.minY + 20, to: r.maxY, by: 60) { t += 1; if !antes.contains(where: { $0.contains(CGPoint(x: x, y: y)) }) { v += 1 } } }
            return v * 100 / max(t, 1)
        }
        antes.append(r)
    }
    return -1
}
let t0 = Date(); var ultimo = -2, n = 0
while Date() < fim { let v = avista(); n += 1; if v != ultimo { print("  \(Int(Date().timeIntervalSince(t0) * 1000)) ms: \(v) % à vista"); fflush(stdout); ultimo = v }; usleep(2000) }
print("  (\(n) olhadas)")
EOF
swiftc -O -o "$RUNNER_TEMP/vigia" "$RUNNER_TEMP/vigia.swift" 2>&1 | grep error
renovar
