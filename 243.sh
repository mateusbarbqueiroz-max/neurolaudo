renovar
fechar; abrir PL01261229 6; rato clique @500,800; sleep 0.5; menu "ROI" "Excluir todos os ROIs desta série"; sleep 0.5; rato clique @569,250; sleep 0.5; menu "ROI" "Excluir todos os ROIs desta série"; sleep 0.5
meio 569 250 19; printf "" | pbcopy; teclar l; sleep 0.5; rato linha @478,375,512,375; sleep 0.6; teclar e; sleep 0.4; rato linha @490,397,502,405; sleep 0.7; foto o1
for i in 1 2 3; do teclar g; sleep 0.9; echo "$i. linha e area no mesmo corte: [$(pbpaste)]"; done; foto o2
rato clique @800,250; sleep 0.5; teclar g; sleep 0.9; echo "4. nada selecionado: [$(pbpaste)]"
