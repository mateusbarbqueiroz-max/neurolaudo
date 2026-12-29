rato clique @1610,676; sleep 1.5; echo "opção: $(defaults read thalesmms.isis.workstation NeuroLaudoTeclasNoLaudo 2>&1 | tail -1)"
open -a TextEdit "$RUNNER_TEMP/laudo.txt"; sleep 1.5; pbcopy < /dev/null
sete 17 "control down, option down"; sleep 2; echo "desligada, copiado: [$(pbpaste | head -c 60)]"
frente; sleep 1.5; teclar n; sleep 1; foto letras; teclar p; sleep 3; foto aviso; sleep 9; echo "N P: $(foco); $(imagens) janelas"; foto np
diario 1m 6
