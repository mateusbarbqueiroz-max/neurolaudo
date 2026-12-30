rato clique @640,1000; sleep 0.5; printf "" | pbcopy
teclar p; sleep 0.5; rato clique @800,985; sleep 0.6; teclar l; sleep 0.5; rato linha @755,960,832,966; sleep 0.7; foto g1; teclar g; sleep 0.9; echo "1. ponto e depois linha: [$(pbpaste)]"; foto g2
teclar f; sleep 0.8; echo "   texto do exame: [$(pbpaste)]"
menu "Visualizador 3D|3D Viewer" "MPR 3D|3D MPR"; sleep 5; foto g3
