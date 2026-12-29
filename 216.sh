printf "" | pbcopy; rato clique @900,200; sleep 0.5; teclar l; sleep 0.4
rato linha @960,300,1130,270 @960,420,1130,460; sleep 0.8; teclar g; sleep 1; foto g-linhas; echo "duas linhas nos platôs: [$(pbpaste)]"; diario 30s 3
rato clique @300,200; sleep 0.5; rato clique @679,55; sleep 1.2; foto g-ferramentas
