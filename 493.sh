ordem() { "$RUNNER_TEMP/ordem" "$@"; }
CO="control down, option down"; ID=thalesmms.isis.workstation
laudo() { osascript -e 'tell application "System Events" to set frontmost of process "TextEdit" to true'; sleep 1.5; }
vigiar() { ("$RUNNER_TEMP/vigia" TextEdit ${1:-3} > "$RUNNER_TEMP/v.txt" &); sleep 0.6; }
visto() { sleep ${1:-2}; cat "$RUNNER_TEMP/v.txt"; echo "   $(ordem avista TextEdit); foco: $(foco)"; }
onde() { ordem | grep "^IsiX" | grep "camada 3" | sed 's/^/   /'; }
fechar_isix; for n in NeuroLaudoEscalas NeuroLaudoASPECTS NeuroLaudoPainel; do defaults delete $ID "NSWindow Frame $n" 2>/dev/null; done; abrir_isix; sleep 2
echo "== 5. o IsiX pelo Dock, uma linha da lista e Enter"; laudo; frente; sleep 2; rato clique @300,252; sleep 1; echo "   lista escolhida: $(ordem avista TextEdit)"; vigiar 12; sete 36; visto 12; lugares | head -2
echo "== 6. painéis na primeira vez, com o laudo na frente"; laudo
sete 14 "$CO"; sleep 2; echo "escalas:"; onde; sete 53; sleep 1
fechar; abrir PL02261229 1; sleep 4; laudo
sete 0 "$CO"; sleep 2; echo "ASPECTS:"; onde; sete 53; sleep 1
sete 45 "$CO"; sleep 3; echo "painel:"; onde; lugares; fotos d4-painel; sete 45 "$CO"; sleep 2
echo "   $(ordem avista TextEdit); foco: $(foco)"
