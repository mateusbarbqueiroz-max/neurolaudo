rato clique @1609,677; sleep 1.5; foto ligado; echo "opção: $(defaults read thalesmms.isis.workstation NeuroLaudoTeclasNoLaudo 2>&1 | tail -1)"
open -a TextEdit "$RUNNER_TEMP/laudo.txt"; sleep 2; echo "na frente: $(foco)"; pbcopy < /dev/null
sete 17 "control down, option down"; sleep 2; echo "⌃⌥T, na frente: $(foco)"; pbpaste; echo
sete 32 "control down, option down"; sleep 12; echo "⌃⌥U, na frente: $(foco)"; rato janelas | head -12; foto comparar
sete 32 "control down, option down"; sleep 6; echo "⌃⌥U de novo, na frente: $(foco); $(imagens) janelas"
diario 1m 8
