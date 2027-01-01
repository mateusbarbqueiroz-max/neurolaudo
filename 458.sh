telas() { osascript "$RUNNER_TEMP/telas.scpt.txt" 2>/dev/null | grep -v '^    \[missing\|^ *$'; }
ID=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/Info.plist")
frente; menu "IsiX DICOM Viewer" "Ajustes…"; sleep 4; rato clique @809,411; sleep 4
osascript -e 'tell application "System Events" to tell process "IsiX DICOM Viewer" to set position of window "Banco de dados" to {300, 31}' 2>&1 | tail -1; sleep 1
rato clique @337,750; sleep 1; rato clique @614,772; sleep 1; rato clique @922,772; sleep 2; foto periodos; teclar "Duas"; sleep 1; rato tecla 36; sleep 1
rato clique @642,835; sleep 2; teclar "10 %"; sleep 1; rato tecla 36; sleep 1; rato clique @337,904; sleep 1; foto pane
for k in AUTOCLEANINGDATE AUTOCLEANINGDATEOPENED AUTOCLEANINGDATEOPENEDDAYS AUTOCLEANINGDATEPRODUCED AUTOCLEANINGSPACE AUTOCLEANINGSPACESIZE dontDeleteStudiesWithComments; do echo "$k = $(defaults read "$ID" $k 2>/dev/null || echo padrão)"; done
osascript -e 'tell application "System Events" to keystroke "w" using command down'; sleep 1
frente; osascript -e 'tell application "System Events" to tell process "IsiX DICOM Viewer" to click menu item "Visualizar limpeza automática..." of menu 1 of menu item "Arquivos e manutenção" of menu 1 of menu bar item "Arquivo" of menu bar 1' >/dev/null 2>&1; sleep 5; foto previa; telas | head -20
