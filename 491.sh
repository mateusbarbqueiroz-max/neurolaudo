ordem() { "$RUNNER_TEMP/ordem" "$@"; }
CO="control down, option down"
laudo() { osascript -e 'tell application "System Events" to set frontmost of process "TextEdit" to true'; sleep 1.5; }
vigiar() { ("$RUNNER_TEMP/vigia" TextEdit ${1:-3} > "$RUNNER_TEMP/v.txt" &); sleep 0.6; }
visto() { sleep ${1:-2}; cat "$RUNNER_TEMP/v.txt"; echo "   $(ordem avista TextEdit); foco: $(foco)"; }
osascript -e 'tell application "System Events" to tell process "TextEdit" to set size of window 1 to {1920, 1040}'
abrir PL03261229 6; sleep 3
echo "== 2. clique em uma imagem, três vezes"; for i in 1 2 3; do laudo; vigiar 3; rato clique @2300,900; visto 2.6; done
echo "== 5. o IsiX pelo Dock, dois cliques em outro exame da lista"; laudo; frente; sleep 2; rato clique @300,232; sleep 0.1; rato clique @300,232; vigiar 8; visto 8; lugares | head -3
echo "== 6. avisos e painéis com o laudo na frente"; laudo
onde() { ordem | grep "^IsiX" | grep "camada 3" | sed 's/^/   /'; }
sete 17 "$CO"; sleep 1.5; echo "técnica:"; onde; sleep 6
sete 14 "$CO"; sleep 2; echo "escalas:"; onde; sete 53; sleep 1
echo "   $(ordem avista TextEdit); foco: $(foco)"
