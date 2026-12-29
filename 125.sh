open -a TextEdit; sleep 1.5; rato linha @450,94,1560,94; sleep 1.5; rato clique @1500,400; sleep 0.7; echo "antes: $(foco)"
foto a-antes
rato rolar @260,850,-1,6; sleep 2; foto a-rolado; echo "teclado depois da roda: $(foco)"
teclar "ditando com as imagens ao lado"; sleep 1.5; foto a-texto; echo "depois de digitar: $(foco)"; rato janelas | head -5
