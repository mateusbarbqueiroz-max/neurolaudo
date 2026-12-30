fechar; abrir PL03261229 6; meio 1244 250 19; menu "ROI" "Excluir todos os ROIs desta série"; sleep 0.6; printf "" | pbcopy
teclar e; sleep 0.5; rato linha @1168,393,1186,405; sleep 0.6; rato linha @1319,393,1337,405; sleep 0.7; teclar g; sleep 0.9; echo "1. ADC, as duas de uma vez: [$(pbpaste)]"; foto j1
rato clique @640,1000; sleep 0.5; menu "ROI" "Excluir todos os ROIs desta série"; sleep 0.6
rato rolar @790,860,1,1 2>/dev/null; teclar l; sleep 0.4; rato linha @740,800,815,806; sleep 0.6; teclar p; sleep 0.4; rato clique @775,826; sleep 0.7; foto j2; teclar g; sleep 0.9; echo "2. linha e ponto: [$(pbpaste)]"; foto j3
menu "ROI" "Excluir todos os ROIs desta série"; sleep 0.6; menu "Visualizador 3D|3D Viewer" "MPR 3D|3D MPR"; sleep 5; foto j4
