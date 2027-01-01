ordem() { "$RUNNER_TEMP/ordem" "$@"; }
CO="control down, option down"
laudo() { osascript -e 'tell application "System Events" to set frontmost of process "TextEdit" to true'; sleep 1.5; }
onde() { ordem | grep "^IsiX" | grep -v "| [^|]* DB \|Loupe" | awk -F ' [|] ' '{ split($4, p, ","); if (p[1] + 0 < 1000 || $3 != "camada 0") print "   " $0 }'; }
fechar
abrir PL02261229 1; sleep 4
laudo; echo "laudo na frente: $(ordem avista TextEdit)"
echo "== escalas (⌃⌥E) com o laudo na frente"; sete 14 "$CO"; sleep 3; onde; ordem avista TextEdit; echo "foco: $(foco)"; fotos a3-escalas; sete 53; sleep 1.5; echo "foco: $(foco)"; ordem avista TextEdit
echo "== ASPECTS (⌃⌥A)"; sete 0 "$CO"; sleep 3; onde; ordem avista TextEdit; echo "foco: $(foco)"; fotos a3-aspects; sete 53; sleep 1.5; echo "foco: $(foco)"; ordem avista TextEdit
echo "== técnica (⌃⌥T): onde sai o aviso"; sete 17 "$CO"; sleep 1.5; onde; ordem avista TextEdit
echo "== painel (⌃⌥N)"; sete 45 "$CO"; sleep 3; onde; ordem avista TextEdit; fotos a3-painel; lugares
