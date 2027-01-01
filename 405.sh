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
cat > "$GITHUB_WORKSPACE/docs/GUIA-INSTALACAO.md" <<'FIMGUIA'
```bash
bash <(curl -fsSL https://raw.githubusercontent.com/mateusbarbqueiroz-max/neurolaudo/main/mac/conferir-pacs.sh)
```

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/mateusbarbqueiroz-max/neurolaudo/main/mac/conferir-pacs.sh) copiar
```

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/mateusbarbqueiroz-max/neurolaudo/main/mac/botao-pacs.sh) osirix
```

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/mateusbarbqueiroz-max/neurolaudo/main/mac/instalar.sh)
```

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/mateusbarbqueiroz-max/neurolaudo/main/mac/instalar-volumetria.sh)
```

FIMGUIA
echo "== o comando do guia com os links no IsiX"
bash <(curl -fsSL https://raw.githubusercontent.com/mateusbarbqueiroz-max/neurolaudo/main/mac/botao-pacs.sh) isix; no_terminal 3 30
echo "== quem aparece como motor de volumetria no complemento"
frente; sleep 1; menu Plug-ins 2>/dev/null; osascript <<'EOF'
tell application "System Events" to tell process "IsiX DICOM Viewer"
  set saida to ""
  repeat with m in (menu items of menu 1 of menu bar item "Janela" of menu bar 1)
    set saida to saida & (name of m as text) & " | "
  end repeat
  return saida
end tell
EOF
open "isix://?methodName=DisplayStudy&AccessionNumber=PL03261229"; sleep 9; foto com
menu Janela "Mostrar barra de ferramentas do viewer 2D"; sleep 2; foto sem; fechar
open "isix://?methodName=DisplayStudy&AccessionNumber=PL03261229"; sleep 9; foto sem2
menu Janela "Ocultar títulos no mosaico"; sleep 2; foto sem3
menu Janela "Ocultar títulos no mosaico"; menu Janela "Mostrar barra de ferramentas do viewer 2D"; sleep 1; fechar
