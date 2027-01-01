telas() { osascript "$RUNNER_TEMP/telas.scpt.txt" | grep -v '^    \[missing\|^ *$'; }
osascript -e 'tell application "TextEdit" to quit saving no' 2>/dev/null
fechar_isix; sleep 1; eval "$(declare -f abrir_isix | sed 's/-AUTOCLEANINGSPACE NO/-AUTOCLEANINGSPACE YES -AUTOCLEANINGSPACESIZE -50/')"; abrir_isix; permitir
pacs P7001 0.05; ls "$RUNNER_TEMP/pacs"; t0=$SECONDS; link atual
for i in 1 2 3 4 5 6; do sleep 4; echo "-- $((SECONDS - t0)) s: janelas $(imagens) | $(telas | grep -i "espaço livre\|limpeza auto" | head -1)"; done; registro 2m | tail -6; foto comAviso
echo "== OK"; t0=$SECONDS; clicar_isix "OK"; for i in 1 2 3 4 5 6 7 8; do sleep 2; echo "-- $((SECONDS - t0)) s: janelas $(imagens)"; done; telas | head -5; registro 1m | tail -9; foto depois
rato janelas | grep -v "Terminal\|Finder" | cut -c1-110 | head -12
