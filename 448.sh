telas() { osascript "$RUNNER_TEMP/telas.scpt.txt" | grep -v '^    \[missing\|^ *$'; }
echo "== antes do OK"; telas | head -12; imagens; foto antesOK; registro 4m | tail -14
echo "== OK"; clicar_isix "OK"; for i in 1 2 3 4; do sleep 3; echo "-- $((i * 3)) s: $(imagens)"; done; telas | head -14; foto depoisOK; registro 1m | tail -8
rato janelas | grep -v "Terminal\|Finder" | cut -c1-110 | head -14
