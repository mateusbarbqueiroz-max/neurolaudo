ordem() { "$RUNNER_TEMP/ordem" "$@"; }
CO="control down, option down"
laudo() { osascript -e 'tell application "System Events" to set frontmost of process "TextEdit" to true'; sleep 1.5; }
onde() { ordem | grep "^IsiX" | grep -v "| [^|]* DB \|Loupe" | awk -F ' [|] ' '{ split($4, p, ","); if (p[1] + 0 < 1000 || $3 != "camada 0") print "   " $0 }'; }
sete 45 "$CO"; sleep 3; echo "painel fechado?"; onde; lugares
echo "== MPR com as imagens no monitor 2"; frente; sleep 1; menu "Visualizador 3D" "MPR 3D"; sleep 12; ordem | grep "^IsiX" | head -8; ordem avista TextEdit; fotos a4-mpr
echo "== concluir (⌃⌥X) com o laudo na frente"; laudo; sete 7 "$CO"; sleep 5; ordem avista TextEdit; echo "foco: $(foco)"; ordem | head -8
echo "== próximo (⌃⌥P)"; sete 35 "$CO"; sleep 14; ordem avista TextEdit; echo "foco: $(foco)"; ordem | head -14; registro 1m | tail -12
