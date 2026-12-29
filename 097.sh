source "$RUNNER_TEMP/passos/compilar.sh"
cat > "$RUNNER_TEMP/opt.swift" <<'SWIFT'
import CoreGraphics
import Foundation
let fonte = CGEventSource(stateID: .hidSystemState), a = CommandLine.arguments, x = Double(a[1])!, y = Double(a[2])!, vezes = Int(a[3])!
CGEvent(mouseEventSource: fonte, mouseType: .mouseMoved, mouseCursorPosition: CGPoint(x: x, y: y), mouseButton: .left)?.post(tap: .cghidEventTap)
usleep(200000)
let desce = CGEvent(keyboardEventSource: fonte, virtualKey: 58, keyDown: true); desce?.flags = .maskAlternate; desce?.post(tap: .cghidEventTap)
usleep(200000)
for _ in 0..<vezes {
    let e = CGEvent(scrollWheelEvent2Source: fonte, units: .line, wheelCount: 1, wheel1: 1, wheel2: 0, wheel3: 0)
    e?.flags = .maskAlternate; e?.post(tap: .cghidEventTap); usleep(150000)
}
CGEvent(keyboardEventSource: fonte, virtualKey: 58, keyDown: false)?.post(tap: .cghidEventTap)
print("estado:", CGEventSource.flagsState(.hidSystemState).rawValue)
SWIFT
xcrun swiftc -o "$RUNNER_TEMP/opt" "$RUNNER_TEMP/opt.swift" 2>&1 | grep error; frente; fechar
abrir PL02261229; sleep 2; foto g0; rato janelas | grep "camada 0" | head -8
rato clique @345,300; sleep 0.3; for i in $(seq 1 24); do rato tecla 124; done; sleep 0.5; foto g1
"$RUNNER_TEMP/opt" 345 300 3; sleep 1; foto g2
"$RUNNER_TEMP/opt" 345 300 6; sleep 1; foto g3
