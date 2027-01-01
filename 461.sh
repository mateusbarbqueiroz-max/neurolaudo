telas() { osascript "$RUNNER_TEMP/telas.scpt.txt" 2>/dev/null | grep -v '^    \[missing\|^ *$'; }
ID=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/Info.plist")
rato clique @337,750; sleep 2; for k in AUTOCLEANINGDATE AUTOCLEANINGDATEOPENED AUTOCLEANINGDATEOPENEDDAYS AUTOCLEANINGSPACESIZE dontDeleteStudiesWithComments; do echo "$k = $(defaults read "$ID" $k 2>/dev/null || echo padrão)"; done
osascript -e 'tell application "System Events" to keystroke "w" using command down'; sleep 1
frente; osascript -e 'tell application "System Events" to tell process "IsiX DICOM Viewer" to click menu item "Visualizar limpeza automática..." of menu 1 of menu item "Arquivos e manutenção" of menu 1 of menu bar item "Arquivo" of menu bar 1' >/dev/null 2>&1; sleep 5; telas | head -6; foto previa
ps -o lstart= -p "$(pgrep -f "$PROCESSO" | head -1)"; date
