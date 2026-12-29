ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/Info.plist")"
fechar; pacs P7102 0.02; defaults write "$ID" NeuroLaudoTrazerAnterior -bool YES
t=$SECONDS; link atual; for i in $(seq 1 50); do sleep 1; anotado 1m "exame anterior.*tra\|trazido\|anterior chegou\|pronto" && break; done; echo "$((SECONDS - t)) s"; sleep 6; foto pacs-quieto; echo "janelas: $(imagens)"; diario 1m 16
rato clique @600,400; teclar u; sleep 8; foto pacs-u; rato janelas | grep "camada 0" | head -5; diario 20s 4
defaults delete "$ID" NeuroLaudoTrazerAnterior; echo "opção desligada: $?"
