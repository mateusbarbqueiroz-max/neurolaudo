diario 1m 6; rato clique @900,600; sleep 0.4; teclar n; sleep 0.3; teclar x; sleep 2.5; foto concluido; [ "$(imagens)" -gt 0 ] && { teclar n; sleep 0.3; teclar x; sleep 2; }
abrir PL04261229 3; foto outro
for i in $(seq 1 25); do sleep 2; anotado 2m "volumetria termin" && break; rato janelas | grep -q "NeuroLaudo\|Volumetria\|Resultado" && break; done
sleep 2; foto tarde; rato janelas | head -12; janelas | head; diario 2m 12
