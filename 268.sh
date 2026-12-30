rato resolucao 1920x1080; sleep 2
abrir PL13261229 5; sleep 2; foto curva
rato janelas | grep "camada 0" | cut -c1-90
teclar n; sleep 0.4; teclar r; sleep 1.2
for p in 477,540 440,467 415,389 401,308 400,226; do rato clique @$p; sleep 0.8; done; foto marcada
rato tecla 36; sleep 1; diario 1m 4
