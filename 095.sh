# PACS fora do ar e um servidor inalcançável na lista: a busca automática não pode abrir janela nem travar a leitura.
source "$RUNNER_TEMP/passos/compilar.sh"
diario() { log show --last ${1:-1m} --style compact --predicate 'subsystem == "app.neurolaudo.isixplugin"' 2>/dev/null | cut -c12-24,81-230 | tail -${2:-8}; }
D=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/Info.plist"); defaults read "$D" SERVERS | head -40
osascript -e 'tell application "System Events" to set visible of process "IsiX DICOM Viewer" to true' >/dev/null 2>&1
grep -n "SERVERS" -r "$RUNNER_TEMP"/*.sh "$RUNNER_TEMP"/passos/*.sh 2>/dev/null | cut -c1-240 | head -5
