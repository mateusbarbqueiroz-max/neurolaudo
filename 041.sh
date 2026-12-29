source "$RUNNER_TEMP/passos/compilar.sh"; renovar
for e in PL03261229 PL01261229 PL04261229 PL02261229; do abrir $e; sleep 3; foto $e; fechar; done
registro 2m | tail -8
