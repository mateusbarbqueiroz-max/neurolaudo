# Os comandos novos da mesa (guia, no_terminal), que chegaram depois de esta sessão entrar na fila.
for f in mac/teste/passos.sh docs/GUIA-INSTALACAO.md; do gh api "repos/$GITHUB_REPOSITORY/contents/$f" -H "Accept: application/vnd.github.raw" > "$RAIZ/$f.novo" && mv "$RAIZ/$f.novo" "$RAIZ/$f"; done
REPO=ThalesMMS/IsiX-DICOM-Viewer-macOS
echo "== arquivos da última versão"; gh api "repos/$REPO/releases/latest" --jq '.tag_name, (.assets[] | "  " + .name + "  " + ((.size / 1048576) | floor | tostring) + " MB")'
NOME="$(gh api "repos/$REPO/releases/latest" --jq '[.assets[].name | select(test("Apple-Silicon")) | select(endswith(".zip"))] | first')"
echo "escolhido: $NOME"
cd ~/Downloads && curl -fsSL -o "$NOME" "https://github.com/$REPO/releases/latest/download/$NOME"
# O Safari marca o que baixa como vindo da internet.
xattr -w com.apple.quarantine "0083;$(printf %x $(date +%s));Safari;$(uuidgen)" "$NOME"
ls /Applications | grep -i "isix\|osirix\|horos" || echo "nenhum IsiX em Aplicativos"
echo "== dois cliques no .zip"; t=$SECONDS; open "$NOME"
for i in $(seq 1 60); do [ -d "IsiX DICOM Viewer.app" ] && break; sleep 1; done; sleep 2
echo "aberto em $((SECONDS - t)) s"; ls -la | tail -5; xattr -p com.apple.quarantine "IsiX DICOM Viewer.app"
echo "== arrastar para Aplicativos"
osascript -e 'tell application "Finder" to move (POSIX file "'"$HOME/Downloads/IsiX DICOM Viewer.app"'" as alias) to (path to applications folder)' 2>&1 | head -3 & sleep 6; foto mover; permitir; wait
ls -d /Applications/IsiX*; xattr -p com.apple.quarantine "/Applications/IsiX DICOM Viewer.app"
spctl --assess --type execute -vv "/Applications/IsiX DICOM Viewer.app" 2>&1 | head -4
echo "== abrir"; open "/Applications/IsiX DICOM Viewer.app" & sleep 5
for i in 1 2 3; do foto abre$i; rato janelas | grep "camada" | cut -c1-120 | head -8; echo --; sleep 3; done
cd - >/dev/null; cp ~/Downloads/*.jpg . 2>/dev/null; true
