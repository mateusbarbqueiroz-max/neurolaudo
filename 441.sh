telas() { osascript "$RUNNER_TEMP/telas.scpt.txt" | grep -v '^    \[missing\|^ *$'; }
B=~/"Exames/IsiX Data/Database.sql"; q() { sqlite3 -readonly "$B" "$1"; }
for m in Arquivo "Visualizador 2D" Janela "Plug-ins" "IsiX DICOM Viewer" Ajuda Formato; do osascript -e "tell application \"System Events\" to tell process \"IsiX DICOM Viewer\" to get name of every menu item of menu 1 of menu bar item \"$m\" of menu bar 1" | tr ',' '\n' | grep -i "limpeza\|laudo\|reconstr" | sed "s/^/$m: /"; done
osascript -e 'tell application "System Events" to tell process "IsiX DICOM Viewer" to get name of every menu item of menu 1 of menu bar item "Arquivo" of menu bar 1' | cut -c1-1500
echo "== chega um exame novo"; open -a "$APP" "$EXAMES/tc-avc"; sleep 3; clicar_isix "Copiar arquivos"
for i in 1 2 3 4 5 6; do sleep 4; echo "-- $((i * 4)) s: $(q 'select group_concat(ZACCESSIONNUMBER) from ZSTUDY')"; done; telas | head -20; foto limpou
log show --last 2m --style compact --predicate 'process == "IsiX DICOM Viewer"' 2>/dev/null | grep -i "clean\|free space\|limpeza" | cut -c1-220 | head -20
