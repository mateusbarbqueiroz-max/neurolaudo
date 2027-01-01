telas() { osascript "$RUNNER_TEMP/telas.scpt.txt" | grep -v '^    \[missing\|^ *$'; }
ID=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/Info.plist")
osascript -e 'tell application "System Events" to keystroke "w" using command down'; sleep 1
frente; teclar q "command down"; for i in $(seq 1 40); do pgrep -f "$PROCESSO" >/dev/null || break; sleep 0.5; done
defaults write "$ID" LinkSchemeSupport -bool YES
ls "$EXAMES" | tr '\n' ' '; df -h / | tail -1
open "/Applications/IsiX DICOM Viewer.app"; for i in $(seq 1 40); do telas | grep -q "Exames DB" && break; sleep 2; done; sleep 6
open -a "$APP" "$EXAMES/tc-cranio" "$EXAMES/rm-encefalo" "$EXAMES/tc-lombar" "$EXAMES/rm-cervical"; sleep 6; telas | head -20; foto importar
