tela2() { screencapture -x -t jpg "$1-0.jpg" "$1.jpg"; rm -f "$1-0.jpg"; }
frente; sleep 1; rato janelas | cut -c1-90 | head -2; osascript -e 'tell application "System Events" to keystroke "w" using command down'; sleep 3; rato janelas | cut -c1-90 | head -4
rato clique "$(na_imagem t2_tse_tra 64 30)"; sleep 1; sete 32; sleep 10; tela2 par; diario 2m 6; sete 45; sleep 0.4; sete 45; sleep 2; tela2 painel; osascript -e 'tell application "System Events" to key code 53'; sleep 1; sete 32; sleep 6; tela2 devolta
