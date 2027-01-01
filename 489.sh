ordem() { "$RUNNER_TEMP/ordem" "$@"; }
CO="control down, option down"
laudo() { osascript -e 'tell application "System Events" to set frontmost of process "TextEdit" to true'; sleep 1.5; }
vigiar() { ("$RUNNER_TEMP/vigia" TextEdit ${1:-3} > "$RUNNER_TEMP/v.txt" &); sleep 0.6; }
visto() { sleep ${1:-2}; cat "$RUNNER_TEMP/v.txt"; echo "   $(ordem avista TextEdit); foco: $(foco)"; }
osascript -e 'tell application "System Events" to tell process "TextEdit" to set size of window 1 to {1920, 1040}'
echo "== 1. exame pelo link, com o laudo na frente"; laudo; vigiar 9
open "isix://?methodName=DisplayStudy&AccessionNumber=PL03261229"; for i in $(seq 1 30); do [ "$(imagens)" -gt 5 ] && break; sleep 0.7; done; visto 4
echo "== 2. clique em uma imagem, três vezes"; for i in 1 2 3; do laudo; vigiar 3; rato clique @2300,900; visto 2.6; done
echo "== 3. o IsiX pelo Dock ou ⌘Tab (lista à vista?)"; laudo; frente; sleep 2; echo "   $(ordem avista TextEdit)"
echo "   e agora um clique na imagem"; rato clique @2900,900; sleep 1.5; echo "   $(ordem avista TextEdit)"
echo "== 4. o IsiX pelo Dock, clique na lista, clique na imagem"; laudo; frente; sleep 2; rato clique @900,700; sleep 1; echo "   depois da lista: $(ordem avista TextEdit)"; rato clique @2300,900; sleep 1.5; echo "   depois da imagem: $(ordem avista TextEdit)"; fotos c2-lista
registro 2m | tail -5
