fechar; sleep 1
cat > modos.swift <<'S'
import CoreGraphics
let o = [kCGDisplayShowDuplicateLowResolutionModes: kCFBooleanTrue] as CFDictionary
let m = (CGDisplayCopyAllDisplayModes(CGMainDisplayID(), o) as? [CGDisplayMode] ?? []).map { "\($0.width)x\($0.height)" }
print(Array(Set(m)).sorted().joined(separator: " "))
S
swift modos.swift
python engine/scripts/make_phantom.py "$RUNNER_TEMP/fantoma" >/dev/null 2>&1 || python3 engine/scripts/make_phantom.py "$RUNNER_TEMP/fantoma" | tail -2
ls "$RUNNER_TEMP/fantoma" | wc -l
open -a "$APP" "$RUNNER_TEMP/fantoma"; sleep 12; clicar_isix "Copy Links|Copiar links"; sleep 14
rato janelas | grep "camada 0" | cut -c1-90; foto fantoma
