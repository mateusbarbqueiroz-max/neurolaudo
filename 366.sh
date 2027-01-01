ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/Info.plist")"
janelas() { rato janelas | grep "camada 0" | grep -v "^ |" | cut -c1-110; }
ativa() { /usr/bin/osascript -e 'tell application "System Events" to tell process "IsiX DICOM Viewer" to get name of (value of attribute "AXFocusedWindow")' 2>&1 | cut -c1-60; }
na_frente() { /usr/bin/osascript -e 'tell application "System Events" to get name of first process whose frontmost is true' 2>&1; }
fechar; fechar_isix; sleep 1
for c in NonViewerScreenIdentities NonViewerScreens ReserveScreenForDB; do defaults delete "$ID" $c 2>/dev/null; done
defaults write "$ID" NeuroLaudoTeclasNoLaudo -bool YES
pkill -x tela; sleep 3; rm -f "$RUNNER_TEMP/tela.txt"; segunda_tela 2560 1440; abrir_isix; sleep 2
for e in "PL04261229 4" "PL01261229 2"; do
  set -- $e; echo "== $1"; abrir $1 $2; sleep 3; janelas | head -3; echo "ativa: $(ativa)"; fechar; sleep 1
done
echo "== com o texto na frente"; abrir PL03261229 6; sleep 3
echo "Laudo de teste" > "$RUNNER_TEMP/laudo.txt"; open -a TextEdit "$RUNNER_TEMP/laudo.txt"; sleep 3; echo "na frente: $(na_frente)"
rato janelas | grep -i laudo | cut -c1-90
CO="control down, option down"
echo "== U"; sete 32 "$CO"; sleep 7; janelas | head -4; echo "na frente: $(na_frente)"
echo "== U sai"; sete 32 "$CO"; sleep 4; janelas | head -4; echo "na frente: $(na_frente)"
echo "== T"; pbcopy < /dev/null; sete 17 "$CO"; sleep 2; pbpaste | head -c 160; echo; echo "na frente: $(na_frente)"
echo "== X"; sete 7 "$CO"; sleep 2; echo "$(imagens) janelas"; sete 7 "$CO"; sleep 3; echo "$(imagens) janelas; na frente: $(na_frente)"
echo "== Z"; sete 6 "$CO"; sleep 8; janelas | head -8; echo "na frente: $(na_frente)"
fotos texto-na-frente
diario 3m | grep -a "comando\|não deu" | tail -12
