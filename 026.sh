source "$RUNNER_TEMP/passos/compilar.sh"
sete() { /usr/bin/osascript -e "tell application \"System Events\" to key code $1 using {$2}" 2>&1; }
frente; rato duplo @300,233; sleep 6; rato clique @345,400; sleep 0.3; for i in $(seq 1 19); do rato tecla 124; done; sleep 0.6; foto a1
teclar u; sleep 3.5; foto a2; registro 1m | tail -3
sete 124 "command down"; sleep 3.5; foto a3; registro 1m | tail -3; rato janelas | head -4
sete 124 "command down"; sleep 3; foto a4; registro 1m | tail -2
teclar u; sleep 2.5; foto a5; rato janelas | head -12
