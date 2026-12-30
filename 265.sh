fechar; abrir PL05261229 5; sleep 2
teclar n; sleep 0.8; foto teclas; teclar n; sleep 1.5; foto painel; teclar n; sleep 0.3; teclar n; sleep 1
teclar n; sleep 0.4; teclar r; sleep 1.2; foto a-cervical
for y in 0.245 0.425 0.581; do rato clique 0.45,$y; sleep 0.7; done; foto b-tres
teclar n; sleep 0.4; teclar t; sleep 2; foto c-outra-tecla
diario 1m 5; pbpaste | head -c 200
