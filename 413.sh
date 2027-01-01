tela2() { screencapture -x -t jpg "$1-0.jpg" "$1.jpg"; rm -f "$1-0.jpg"; }
frente; rato tecla 36; sleep 1; menu "Visualizador 3D" "MPR 3D"; sleep 14; rato janelas | cut -c1-120 | head -5; tela2 mpr
