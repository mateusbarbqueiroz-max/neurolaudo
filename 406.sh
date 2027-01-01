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
bash <(curl -fsSL https://raw.githubusercontent.com/mateusbarbqueiroz-max/neurolaudo/main/mac/botao-pacs.sh) isix
pgrep -fl fake_pacs | head -2 || pacs P7001 0.05
# janelas até N, a partir de um clique no botão do PACS com o IsiX fechado
chegar() {
  local t0 p="" u="" n=0 m q=0; t0=$(ms); link "$1"
  while [ $(( $(ms) - t0 )) -lt 45000 ]; do m=$(imagens 2>/dev/null || echo 0); m=${m:-0}; [ -z "$p" ] && [ "$m" -ge 1 ] && p=$(( $(ms) - t0 )); [ "$m" != "$n" ] && { n=$m; u=$(( $(ms) - t0 )); q=0; }; q=$((q + 1)); [ "$n" -ge "$2" ] && [ $q -gt 25 ] && break; done
  echo "   $1: primeira janela $p ms, $n janelas em $u ms"
}
sair; sleep 2; pgrep -f "$PROCESSO" && echo "ainda aberto"
echo "== IsiX fechado, exame que só está no PACS (o anterior)"; agora; chegar anterior 4; sleep 3; foto chegou; diario 1m 12; registro 1m | tail -5
sair; sleep 2
echo "== IsiX fechado, exame que já está no Mac"; agora; chegar atual 4; sleep 2; foto jaestava; diario 1m 8
tail -5 "$RUNNER_TEMP/pacs.txt"; rato janelas | cut -c1-120 | head -12
