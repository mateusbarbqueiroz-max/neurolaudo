ms() { python3 -c 'import time; print(int(time.time()*1000))'; }
ID=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/Info.plist")
CH="NSToolbar Configuration Viewer Toolbar Identifier"
sair() { frente; teclar q "command down"; for i in $(seq 1 20); do pgrep -f "$PROCESSO" >/dev/null || break; sleep 0.5; done; fechar_isix; }
# medir ACESSO JANELAS: por link; quando aparece a primeira janela e a última.
medir() {
  local t0 p="" u="" n=0 m q=0 i; t0=$(ms); open "isix://?methodName=DisplayStudy&AccessionNumber=$1"
  while [ $(( $(ms) - t0 )) -lt 15000 ]; do m=$(imagens); [ -z "$p" ] && [ "$m" -ge 1 ] && p=$(( $(ms) - t0 )); [ "$m" != "$n" ] && { n=$m; u=$(( $(ms) - t0 )); q=0; }; q=$((q + 1)); [ "$n" -ge "$2" ] && [ $q -gt 10 ] && break; done
  echo "   $1: primeira $p ms, $n janelas em $u ms"
}
sair; defaults write "$ID" automaticWorkspaceLoad -bool NO
echo "== barra de fábrica"; open "$APP"; sleep 9; agora
for v in 1 2 3; do medir PL03261229 7; sleep 1; fechar; done; diario 2m 14
sair
defaults write "$ID" "$CH" -dict "TB Display Mode" -int 1 "TB Icon Size Mode" -int 1 "TB Size Mode" -int 1 "TB Is Shown" -bool YES "TB Item Identifiers" -array DatabaseWindow.icns Tools WLWW Sync.pdf
defaults read "$ID" "$CH" | tr -d '\n' | cut -c1-300; echo
echo "== barra com 4 itens"; open "$APP"; sleep 9
for v in 1 2 3; do medir PL03261229 7; sleep 1; [ $v = 3 ] && foto enxuta; fechar; done
