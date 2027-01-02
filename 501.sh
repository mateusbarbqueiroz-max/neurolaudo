ordem() { "$RUNNER_TEMP/ordem" "$@"; }
CO="control down, option down"
laudo() { osascript -e 'tell application "System Events" to set frontmost of process "TextEdit" to true'; sleep 1.5; }
olhe() { echo "   $(ordem avista TextEdit); foco: $(foco)"; }
onde() { ordem | grep "^IsiX" | grep "camada 3" | sed 's/^/   /'; }
osascript -e 'tell application "System Events" to tell process "TextEdit" to set size of window 1 to {1920, 1040}'
abrir PL03261229 6; sleep 4
echo "== 9. clique na imagem e, logo depois, a lista pelo menu"; laudo; rato clique @2300,900; sleep 1.2; olhe
menu "Arquivo" "Mostrar janela do banco de dados"; sleep 0.3; olhe; sleep 3; echo "   3 s depois"; olhe
echo "   e um clique na imagem:"; rato clique @2300,900; sleep 1.5; olhe
echo "== 10. concluir com X, com o IsiX na frente (a lista aparece para escolher o próximo?)"; laudo; rato clique @2300,900; sleep 2; olhe
sete 7 "$CO"; sleep 5; olhe; lugares | head -3; fotos e1-concluir
echo "   Enter abre o próximo?"; sete 36; sleep 12; olhe; lugares | head -3
echo "== 11. ajuda e texto das medidas com o laudo na frente"; laudo
sete 4 "$CO"; sleep 2.5; echo "ajuda:"; ordem | grep "^IsiX" | head -4 | sed 's/^/   /'; olhe; fotos e1-ajuda; sete 53; sleep 1; olhe
registro 2m | tail -4
