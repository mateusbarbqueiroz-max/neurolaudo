source "$RUNNER_TEMP/passos/compilar.sh"; frente
abrir PL03260110 1; sleep 6; foto b1; rato janelas | grep "camada 0" | head -12
teclar u; sleep 7; foto b2; rato janelas | grep "camada 0" | head -12
abrir PL03260110 1; sleep 6; foto b3; rato janelas | grep "camada 0" | head -12
registro 1m | tail -14
