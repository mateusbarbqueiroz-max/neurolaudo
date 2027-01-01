telas() { osascript "$RUNNER_TEMP/telas.scpt.txt" | grep -v '^    \[missing\|^ *$'; }
ID=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/Info.plist")
clicar_isix "OK"; sleep 2; fechar; sleep 2
frente; menu "IsiX DICOM Viewer" "Ajustes…"; sleep 4; rato janelas | grep -i "camada 0" | grep -i "isix\|Banco\|Prefer" | cut -c1-120 | head -4
osascript -e 'tell application "System Events" to tell process "IsiX DICOM Viewer" to set position of window "Preferências do IsiX DICOM Viewer" to {683, 314}' 2>/dev/null; sleep 1
rato clique @809,411; sleep 4
osascript -e 'tell application "System Events" to tell process "IsiX DICOM Viewer" to set position of window "Banco de dados" to {300, 31}' 2>&1; sleep 1; foto pane1
rato clique @643,834; sleep 2; foto menu10; teclar "10 %"; sleep 1; rato tecla 36; sleep 1
rato clique @336,904; sleep 1; foto pane2
defaults read "$ID" AUTOCLEANINGSPACESIZE; defaults read "$ID" dontDeleteStudiesWithComments; defaults read "$ID" AUTOCLEANINGSPACE
osascript -e 'tell application "System Events" to keystroke "w" using command down'; sleep 1
menu Arquivo "Arquivos e manutenção" 2>/dev/null | head -2
osascript -e 'tell application "System Events" to tell process "IsiX DICOM Viewer" to get name of every menu item of menu 1 of menu item "Arquivos e manutenção" of menu 1 of menu bar item "Arquivo" of menu bar 1' | cut -c1-600
