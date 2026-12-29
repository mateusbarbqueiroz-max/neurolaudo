abrir PL05261229 3; foto reaberto; rato janelas | grep "camada 0" | head -9
rato clique @400,400; sleep 0.5; teclar k; sleep 5; foto k; rato janelas | grep -c "camada 0"
rato clique @400,400; sleep 0.3; teclar n; sleep 0.3; teclar x; sleep 3; foto nx; diario 50s 5
