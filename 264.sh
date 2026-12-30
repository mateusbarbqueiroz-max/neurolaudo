menu "ROI" "Excluir todos os ROIs desta série"; sleep 1
teclar e; sleep 1
rato linha 0.41,0.565,0.42,0.575 0.59,0.565,0.60,0.575; sleep 1
printf "" | pbcopy; teclar g; sleep 2; foto area; pbpaste; echo
menu "ROI" "Excluir todos os ROIs desta série"; sleep 1
fechar; abrir PL04261229 5; sleep 2
teclar r "control down, option down"; sleep 2
for y in 0.89 0.735 0.581 0.425; do rato clique 0.45,$y; sleep 1; done
foto coluna; rato tecla 36; sleep 2; foto coluna-fim
diario 1m 4
