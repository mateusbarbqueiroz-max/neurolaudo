frente; sleep 1; rato clique "$(na_imagem t2_tse_sag 30 64)"; sleep 1
tela2() { screencapture -x -t jpg "$1-0.jpg" "$1.jpg"; rm -f "$1-0.jpg"; }
sete 45; sleep 0.3; sete 15; sleep 2; tela2 niveis0
for d in "80.2 112.2" "69.4 91" "61.9 68.3" "58 44.8" "57.9 21"; do rato clique "$(na_imagem t2_tse_sag $d)"; sleep 1.5; done; sleep 1; tela2 niveis1; diario 1m 8
