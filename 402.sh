ms() { python3 -c 'import time; print(int(time.time()*1000))'; }
ID=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/Info.plist")
sair() { frente; teclar q "command down"; for i in $(seq 1 20); do pgrep -f "$PROCESSO" >/dev/null || break; sleep 0.5; done; fechar_isix; }
medir() {
  local t0 p="" u="" n=0 m q=0 i; t0=$(ms); open "isix://?methodName=DisplayStudy&AccessionNumber=$1"
  while [ $(( $(ms) - t0 )) -lt 15000 ]; do m=$(imagens); [ -z "$p" ] && [ "$m" -ge 1 ] && p=$(( $(ms) - t0 )); [ "$m" != "$n" ] && { n=$m; u=$(( $(ms) - t0 )); q=0; }; q=$((q + 1)); [ "$n" -ge "$2" ] && [ $q -gt 10 ] && break; done
  echo "   $1: primeira $p ms, $n janelas em $u ms"
}
# barra ITEM...: a barra de ferramentas do visualizador 2D só com estes itens; sem nada, a de fábrica. Com o IsiX fechado.
barra() {
  defaults export "$ID" "$RUNNER_TEMP/b.plist"; python3 - "$RUNNER_TEMP/b.plist" "$@" <<'EOF'
import plistlib, sys
p = plistlib.load(open(sys.argv[1], "rb")); k = "NSToolbar Configuration Viewer Toolbar Identifier"
c = {"TB Display Mode": 1, "TB Icon Size Mode": 1, "TB Size Mode": 1, "TB Is Shown": True}
if sys.argv[2:]: c["TB Item Identifiers"] = sys.argv[2:]; c["TB Default Item Identifiers"] = sys.argv[2:]
p[k] = c; plistlib.dump(p, open(sys.argv[1], "wb"))
EOF
  defaults import "$ID" "$RUNNER_TEMP/b.plist"
}
perfil() { sudo sample "$(pgrep -f "$PROCESSO" | head -1)" "$1" 1 -file "$PWD/$2.txt" > "$PWD/$2.log" 2>&1; sudo chown "$(id -u)" "$PWD/$2.txt"; }
T="DatabaseWindow.icns WindowsTiling SeriesPopup Annotations Patient Tools WLWW Reconstruction Orientation Fusion QTExport.pdf Sync.pdf PropagateSettings Play.pdf Speed MIP.tif XML.icns"
pkill -f "instalar-volumetria" ; uptime
NL=$(defaults read "$ID" 2>/dev/null | grep -o 'IsiX.Planar[^" ]*' | head -1); [ -z "$NL" ] && NL=$(strings -a "$APP/Contents/MacOS/"* 2>/dev/null | grep -m1 "IsiX.Planar"); echo "identificador: $NL"
rodada() { local nome="$1"; shift; sair; barra "$@"; open "$APP"; sleep 7; echo "== $nome ($# itens)"; for v in 1 2 3 4 5; do medir PL03261229 7; sleep 0.5; fechar; done; }
rodada "fábrica, sem lista guardada"
rodada "os 17, sem o NeuroLaudo" $T
rodada "fábrica de novo"
sair; defaults export "$ID" "$RUNNER_TEMP/b.plist"; python3 - "$RUNNER_TEMP/b.plist" <<'EOF'
import plistlib, sys
p = plistlib.load(open(sys.argv[1], "rb")); print(p.get("NSToolbar Configuration Viewer Toolbar Identifier"))
EOF
