source "$RUNNER_TEMP/passos/compilar.sh"; renovar
rato duplo @300,233; sleep 6; rato clique @345,400; sleep 0.3; for i in $(seq 1 19); do rato tecla 124; done; sleep 0.6
teclar u; sleep 3; sete 124 "command down"; sleep 2.5; registro 1m | grep DEBUG; echo ----
teclar u; sleep 2.5; foto a5; rato janelas | head -12; registro 1m | grep DEBUG | tail -12
