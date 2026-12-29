sete 53; sleep 0.4; rato clique @1600,140; sleep 0.6; printf "" | pbcopy
rato clique @679,55; sleep 1; rato clique @772,506; sleep 0.8
rato clique @1500,450; sleep 0.4; rato clique @1680,420; sleep 0.4; rato clique @1500,650; sleep 0.4; rato clique @1680,700; sleep 0.8; foto i-cobb0
teclar g; sleep 1; foto i-cobb; echo "ferramenta de Cobb: [$(pbpaste)]"; diario 30s 3
printf "" | pbcopy; teclar g; sleep 1; echo "de novo: [$(pbpaste)]"
teclar n; sleep 0.5; teclar n; sleep 1.5; foto i-painel
