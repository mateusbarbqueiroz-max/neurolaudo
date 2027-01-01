osascript -e 'tell application "TextEdit" to quit' >/dev/null 2>&1; fechar_isix; segunda_tela retina 1080 1920 | head -3
ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/Info.plist")"
defaults write "$ID" NonViewerScreenIdentities -dict; defaults write "$ID" NonViewerScreens -array; defaults write "$ID" ReserveScreenForDB -bool NO
abrir_isix; abrir PL03261229 6; sleep 6; rato janelas | grep "| camada 0 |" | grep -v "^ |" | cut -c1-90
X=$(rato janelas | grep "| camada 0 |" | grep -v "^ |\|DB |" | awk -F ' [|] ' '{split($3,p,","); if (p[1]>=1920) {print $1; exit}}'); echo "na Retina: $X"
read x y l a <<< "$(janela "$X")"; rato clique "@$((x + l / 2)),$((y + a / 2))"; sleep 2
sete 32; sleep 12; fotos par; rato janelas | grep "| camada 0 |" | grep -v "^ |" | cut -c1-90; diario 2m 6
