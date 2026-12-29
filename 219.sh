sete 53; sleep 0.4; rato clique @1600,118; sleep 0.6; printf "" | pbcopy
rato clique @679,55; sleep 1.4; rato clique @772,506; sleep 0.8
rato clique @1500,450; sleep 0.4; rato clique @1680,420; sleep 0.4; rato clique @1500,650; sleep 0.4; foto j-cobb0
teclar g; sleep 1; echo "com três pontos: [$(pbpaste)]"; rato clique @1680,700; sleep 0.8
teclar g; sleep 1; foto j-cobb; echo "ferramenta de Cobb: [$(pbpaste)]"; diario 30s 4
printf "" | pbcopy; teclar g; sleep 1; echo "de novo: [$(pbpaste)]"
