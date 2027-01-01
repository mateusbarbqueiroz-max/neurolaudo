telas() { osascript "$RUNNER_TEMP/telas.scpt.txt" 2>/dev/null | grep -v '^    \[missing\|^ *$'; }
ID=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/Info.plist")
v() { echo "$1: $(for k in AUTOCLEANINGDATE AUTOCLEANINGDATEOPENED AUTOCLEANINGDATEPRODUCED; do printf '%s ' "$(defaults read "$ID" $k 2>/dev/null || echo -)"; done)"; }
osascript -e 'tell application "System Events" to keystroke "w" using command down'; sleep 1; frente; menu "IsiX DICOM Viewer" "Ajustes…"; sleep 4; rato janelas | grep -i "camada 0" | head -3 | cut -c1-90
L=$(rato janelas | grep "^Prefer" | sed 's/.*| \([0-9]*\),\([0-9]*\) .*/\1 \2/'); set -- $L; rato clique "@$(($1 + 126)),$(($2 + 97))"; sleep 4; foto p0
osascript -e 'tell application "System Events" to tell process "IsiX DICOM Viewer" to set position of window "Banco de dados" to {300, 31}' 2>&1 | tail -1; sleep 1
v antes; rato clique @337,750; sleep 2; v "1 clique na caixa principal"; foto p1; rato clique @337,750; sleep 2; v "2 cliques"; foto p2
