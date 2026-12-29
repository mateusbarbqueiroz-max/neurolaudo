fechar; abrir PL05261229 3
rato clique @400,400; sleep 1; teclar l; sleep 0.7; rato linha @380,300,480,300; sleep 1.5; rato linha @380,450,480,450; sleep 1.5; foto linha
fechar; echo "fechado às $(agora)"; sleep 30; echo "janelas depois de 30 s: $(imagens)"; foto fechado; diario 1m 8
