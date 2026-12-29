fechar; abrir PL03261229 6; meio 344 250 19; teclar l; sleep 0.5; printf "" | pbcopy
rato linha @220,360,400,360 @310,300,310,420; sleep 0.7; teclar g; sleep 0.9; echo "axial: [$(pbpaste)]"
rato clique @790,700; sleep 0.6; teclar l; sleep 0.4; rato linha @794,820,794,890; sleep 0.7; teclar g; sleep 0.9; echo "altura no sagital: [$(pbpaste)]"; foto c1
teclar f; sleep 0.9; echo "   texto: [$(pbpaste)]"
fechar; abrir PL04261229 4; rato clique @900,200; sleep 0.5; teclar l; sleep 0.4
rato linha @960,300,1130,270; sleep 0.6; teclar g; sleep 0.9; echo "platô 1: [$(pbpaste)]"
rato linha @960,420,1130,460; sleep 0.6; teclar g; sleep 0.9; echo "platô 2: [$(pbpaste)]"
menu "ROI" "Seleção" "Selecionar todos os ROIs desta série"; sleep 0.6; teclar g; sleep 0.9; foto c2; echo "os dois selecionados: [$(pbpaste)]"
teclar f; sleep 0.9; echo "   texto: [$(pbpaste)]"; diario 1m 3
