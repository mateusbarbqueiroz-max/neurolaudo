source "$RUNNER_TEMP/passos/compilar.sh"; frente; sleep 0.3
rato clique @700,252; sleep 0.6; rato duplo @700,252; sleep 10; foto t1; teclar j; sleep 4; foto t2
teclar n; sleep 0.2; teclar n; sleep 0.8; foto t3
menu "Plug-ins" "Outros" "NeuroLaudo: ajuda"; sleep 1.2; foto t4; rato tecla 53
registro 1m | tail -6
