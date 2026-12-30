fechar; sleep 1
abrir PL04261229 5
sleep 1; foto a-reaberto
fechar; sleep 1
abrir PL08261229 4
sleep 1; rato janelas | grep "camada 0" | cut -c1-90; foto b-tc
menu "Visualizador 3D|3D Viewer" "MPR 3D|3D MPR"; sleep 12; foto c-mpr
rato janelas | grep "camada 0" | cut -c1-90
diario 1m 4
