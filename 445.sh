telas() { osascript "$RUNNER_TEMP/telas.scpt.txt" | grep -v '^    \[missing\|^ *$'; }
ID=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/Info.plist")
frente; menu "IsiX DICOM Viewer" "Ajustes…"; sleep 4; rato clique @426,134; sleep 4; foto pane0
rato janelas | grep "Banco de dados" | head -2
osascript -e 'tell application "System Events" to tell process "IsiX DICOM Viewer" to set position of window "Banco de dados" to {300, 31}' 2>&1; sleep 1
rato clique @643,834; sleep 2; foto menu10; teclar "10 %"; sleep 1; rato tecla 36; sleep 1
rato clique @336,904; sleep 1; foto pane2
for k in AUTOCLEANINGSPACESIZE dontDeleteStudiesWithComments AUTOCLEANINGSPACE AutocleanSpaceMode; do echo "$k = $(defaults read "$ID" $k 2>/dev/null || echo padrão)"; done
