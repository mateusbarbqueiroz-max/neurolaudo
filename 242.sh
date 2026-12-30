fechar; abrir PL01261229 6; rato clique @500,800; sleep 0.5; menu "ROI" "Excluir todos os ROIs desta série"; sleep 0.5; rato clique @569,250; sleep 0.5; menu "ROI" "Excluir todos os ROIs desta série"; sleep 0.5
meio 569 250 19; printf "" | pbcopy; teclar l; sleep 0.5; rato linha @478,393,512,393; sleep 0.6; teclar e; sleep 0.4; rato linha @494,393,506,401; sleep 0.7
teclar g; sleep 0.9; echo "1. linha e area no mesmo corte: [$(pbpaste)]"; foto n1; teclar g; sleep 0.9; echo "2. G de novo: [$(pbpaste)]"; foto n2
rato clique @800,250; sleep 0.5; teclar g; sleep 0.9; echo "3. nada selecionado: [$(pbpaste)]"
teclar f; sleep 0.8; echo "   texto do exame: [$(pbpaste)]"
menu "Visualizador 3D|3D Viewer" "MPR 3D|3D MPR"; sleep 5; teclar e; sleep 0.5; rato linha @430,860,440,868; sleep 0.7; foto n3; teclar g "control down, option down"; sleep 1.2; foto n4; echo "4. area no MPR: [$(pbpaste)]"
