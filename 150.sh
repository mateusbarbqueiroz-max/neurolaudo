abrir PL04261229 3; echo "painel de escalas na tela do outro paciente: $(rato janelas | grep -c Escalas)"; foto outro
abrir PL03261229 6; rato clique @400,400; sleep 0.5; echo x | pbcopy; teclar n; sleep 0.3; teclar f; sleep 2.5; echo "frases do primeiro: $(pbpaste)"; diario 1m 5
