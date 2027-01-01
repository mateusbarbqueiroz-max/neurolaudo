segunda_tela 2560 1440
fechar_isix; abrir_isix; permitir; sleep 1; frente; sleep 1
echo "== janelas com a lista aberta"; rato janelas | head -12
ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/Info.plist")"
echo "== preferências de tela"; defaults read "$ID" | grep -iE "screen|tiling" | head -20
echo "== RM de encéfalo"; t0=$SECONDS; abrir PL03261229 6; sleep 8; echo "$((SECONDS - t0)) s"; rato janelas | grep "camada 0"
fotos abre
