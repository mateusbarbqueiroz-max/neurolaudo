telas() { osascript "$RUNNER_TEMP/telas.scpt.txt" | grep -v '^    \[missing\|^ *$'; }
ID=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/Info.plist")
B=~/"Exames/IsiX Data/Database.sql"; q() { sqlite3 "$B" "$1"; }
osascript -e 'tell application "System Events" to keystroke "w" using command down'; sleep 1
frente; osascript -e 'tell application "System Events" to tell process "IsiX DICOM Viewer" to click menu item "Visualizar limpeza automática..." of menu 1 of menu item "Arquivos e manutenção" of menu 1 of menu bar item "Arquivo" of menu bar 1' >/dev/null 2>&1; sleep 5; foto previa; telas | head -30
osascript -e 'tell application "System Events" to keystroke "w" using command down'; sleep 1
frente; teclar q "command down"; for i in $(seq 1 40); do pgrep -f "$PROCESSO" >/dev/null || break; sleep 0.5; done; pgrep -fl "$PROCESSO" || echo "IsiX fechado"
q '.tables' | tr -s ' \n' ' '; q 'select Z_PK, ZNAME, ZINDEX from ZALBUM' | head -20
q 'pragma table_info(Z_1STUDIES)' ; q 'pragma table_info(Z_2ALBUMS)'
