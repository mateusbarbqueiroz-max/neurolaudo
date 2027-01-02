ordem() { "$RUNNER_TEMP/ordem" "$@"; }
CO="control down, option down"
laudo() { osascript -e 'tell application "System Events" to set frontmost of process "TextEdit" to true'; sleep 1.5; }
vigiar() { ("$RUNNER_TEMP/vigia" TextEdit ${1:-3} > "$RUNNER_TEMP/v.txt" &); sleep 0.6; }
visto() { sleep ${1:-2}; cat "$RUNNER_TEMP/v.txt"; echo "   $(ordem avista TextEdit); foco: $(foco)"; }
fechar; pacs P7001 0.05
echo "== 7. exame que vem do PACS pelo botão"; laudo; vigiar 45; link atual; visto 45; lugares | head -3; registro 1m | tail -5
