fechar; abrir PL01261229 6; meio 569 250 19; printf "" | pbcopy
teclar e; sleep 0.5; rato linha @478,379,512,407; sleep 0.7; teclar g; sleep 0.9; echo "1. TC, uma area: [$(pbpaste)]"; foto c1
rato linha @628,379,662,407; sleep 0.7; teclar g; sleep 0.9; echo "2. TC, com o outro lado: [$(pbpaste)]"; foto c2
teclar f; sleep 0.8; echo "   texto do exame: [$(pbpaste)]"
fechar; abrir PL03261229 6; meio 1244 250 19; printf "" | pbcopy
teclar e; sleep 0.5; rato linha @1152,378,1186,406; sleep 0.7; teclar g; sleep 0.9; echo "3. ADC, uma area: [$(pbpaste)]"
rato linha @1303,378,1337,406; sleep 0.7; teclar g; sleep 0.9; echo "4. ADC, com o outro lado: [$(pbpaste)]"; foto c3
rato clique @790,700; sleep 0.6; teclar l; sleep 0.4; rato linha @755,960,832,966; sleep 0.6; teclar p; sleep 0.4; rato clique @800,985; sleep 0.7; foto c4; teclar g; sleep 0.9; echo "5. tonsilas: [$(pbpaste)]"; foto c5
sete 51; sleep 0.5; rato clique @800,950; sleep 0.7; teclar g; sleep 0.9; echo "6. ponto refeito acima: [$(pbpaste)]"; foto c6
teclar f; sleep 0.8; echo "   texto do exame: [$(pbpaste)]"; diario 1m 6
