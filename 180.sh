cat > "$RUNNER_TEMP/todas.swift" <<'S'
import CoreGraphics
import Foundation
for w in (CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as? [[String: Any]] ?? []) where ((w[kCGWindowOwnerName as String] as? String) ?? "").contains("IsiX") {
    let b = w[kCGWindowBounds as String] as? [String: Any] ?? [:]
    print(w[kCGWindowName as String] ?? "-", "| camada", w[kCGWindowLayer as String] ?? "", "| na tela", w[kCGWindowIsOnscreen as String] ?? 0, "| alfa", w[kCGWindowAlpha as String] ?? "", "|", b["X"] ?? "", b["Y"] ?? "", b["Width"] ?? "", b["Height"] ?? "")
}
S
swiftc -O "$RUNNER_TEMP/todas.swift" -o "$RUNNER_TEMP/todas" 2>&1 | head -5; echo "agora:"; "$RUNNER_TEMP/todas" | head -20
log show --last 3m --style compact --predicate 'process == "IsiX DICOM Viewer" AND (eventMessage CONTAINS[c] "window" OR eventMessage CONTAINS[c] "restor")' 2>/dev/null | cut -c1-230 | tail -25
