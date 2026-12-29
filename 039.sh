source "$RUNNER_TEMP/passos/compilar.sh"; renovar
for e in PL03261229 PL01261229; do abrir $e; sleep 4; foto $e; registro 1m | grep "DEBUG" | tail -14; fechar; done
