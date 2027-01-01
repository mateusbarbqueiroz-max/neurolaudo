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
quem() { osascript -l JavaScript -e 'ObjC.import("AppKit"); $.NSWorkspace.sharedWorkspace.URLForApplicationToOpenURL($.NSURL.URLWithString("osirix://teste")).path.js'; }
rodada() { echo "== $1"; for v in 1 2 3 4; do medir PL03261229 7; sleep 0.5; [ $v = 4 ] && foto "$2"; fechar; done; }
sair; barra; defaults write "$ID" USEALWAYSTOOLBARPANEL2 -bool NO; open "$APP"; sleep 8
rodada "barra dentro de cada janela" dentro
open "isix://?methodName=DisplayStudy&AccessionNumber=PL03261229"; sleep 9
menu Janela "Mostrar barra de ferramentas do visualizador 2D" || osascript -e 'tell application "System Events" to tell process "IsiX DICOM Viewer" to get name of every menu item of menu 1 of menu bar item "Janela" of menu bar 1'
sleep 1; foto escondida; fechar
rodada "barra dentro de cada janela, escondida" escondida2
sair; defaults delete "$ID" USEALWAYSTOOLBARPANEL2; open "$APP"; sleep 8
rodada "de fábrica" fabrica
echo "agora: $(quem)"
