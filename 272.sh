rato resolucao 1920x1080; sleep 2
abrir PL13261229 5; sleep 2
rato clique @420,900; sleep 0.8; rato clique @420,900; sleep 0.8
for i in $(seq -w 1 20); do screencapture -x -R119,592,1200,488 -t jpg j$i.jpg; rato tecla 124; sleep 0.6; done
diario 2m 4
