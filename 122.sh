# Painel: imagens ao lado dele.
ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/Info.plist")"
fechar; abrir PL01261229 3; rato clique @500,500; sleep 0.5; foto so-hoje
teclar n; sleep 0.3; teclar n; sleep 6; foto painel; rato janelas | head -14
echo "área: $(defaults read "$ID" TilingArea 2>&1)"
rato clique @500,500; teclar u; sleep 8; foto painel-u; rato janelas | grep "camada 0" | head -6
diario 1m 8
