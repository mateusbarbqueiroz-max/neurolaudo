p() { sete "$1" "control down, option down"; }
open -a TextEdit "$RUNNER_TEMP/laudo.txt"; sleep 1.5; echo "na frente: $(foco)"
p 35; sleep 11; echo "P: $(foco); $(imagens) janelas"; foto p1
p 17; sleep 2; sete 9 "command down"; sleep 1
p 7; sleep 3; echo "X: $(foco); $(imagens) janelas"; foto x1
p 7; sleep 2
p 35; sleep 11; echo "P: $(foco); $(imagens) janelas"; foto p2
p 35; sleep 11; echo "P, pulando: $(foco); $(imagens) janelas"; foto p3
p 6; sleep 11; echo "Z: $(foco); $(imagens) janelas"; foto z1
diario 2m 24
