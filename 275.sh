rato tecla 124; sleep 0.5
rato clique @125,631; sleep 1.2; screencapture -x -R119,592,1200,488 -t jpg salto1.jpg
rato clique @712,631; sleep 1.2; screencapture -x -R119,592,1200,488 -t jpg salto2.jpg
rato clique @420,130; sleep 0.8
menu "Visualizador 3D|3D Viewer" "MPR 3D|3D MPR"; sleep 9; foto mpr
rato janelas | grep "camada 0" | cut -c1-90 | head -4
