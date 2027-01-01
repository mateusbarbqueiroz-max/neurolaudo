banco() { rato janelas | grep "camada 0" | grep -v "^ |"; }
ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/Info.plist")"
defaults read "$ID" NonViewerScreenIdentities; defaults read "$ID" NonViewerScreens
fechar; fechar_isix
defaults write "$ID" NonViewerScreenIdentities -dict; defaults write "$ID" NonViewerScreens -array; defaults write "$ID" ReserveScreenForDB -bool NO
abrir_isix; permitir; sleep 1; frente; sleep 1
echo "== RM de encéfalo nas duas telas"; abrir PL03261229 6; sleep 8; banco; fotos duas
echo "== U com a frente na tela da esquerda"; rato clique @300,400; sleep 0.5; teclar u; sleep 11; rato janelas | grep -v "^ |"; fotos duas-u
echo "== U de novo"; teclar u; sleep 8; banco
registro 1m | tail -8 | cut -c1-200
