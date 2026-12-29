frente; sleep 0.5; rato clique @943,95; sleep 3; rato janelas | head -5
open -a TextEdit; sleep 1.5; rato clique @1500,400; sleep 0.7; echo "antes: $(foco)"; foto a-antes
rato rolar @260,850,-1,6; sleep 2; foto a-rolado; echo "teclado depois da roda: $(foco)"
teclar " e mais texto"; sleep 1.5; foto a-texto; echo "depois de digitar: $(foco)"
