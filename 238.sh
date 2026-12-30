fechar; abrir PL01261229 6; meio 569 250 19; menu "ROI" "Excluir todos os ROIs desta série"; sleep 0.8; foto i0; printf "" | pbcopy
teclar e; sleep 0.5; rato linha @494,393,514,407; sleep 0.7; teclar g; sleep 0.9; echo "1. TC, uma area: [$(pbpaste)]"
rato linha @644,393,664,407; sleep 0.7; teclar g; sleep 0.9; echo "2. TC, com o outro lado: [$(pbpaste)]"; foto i1
rato clique @474,393; sleep 0.6; teclar g; sleep 0.9; echo "3. depois de clicar na primeira: [$(pbpaste)]"; foto i2
rato clique @500,800; sleep 0.5; menu "ROI" "Excluir todos os ROIs desta série"; sleep 0.6; teclar l; sleep 0.5; printf "" | pbcopy
rato linha @530,950,606,956; sleep 0.7; rato linha @560,985,562,956; sleep 0.7; foto i3; teclar g; sleep 0.9; echo "4. tonsilas com duas linhas: [$(pbpaste)]"; foto i4
teclar g; sleep 0.9; echo "5. G de novo: [$(pbpaste)]"; teclar f; sleep 0.8; echo "   texto do exame: [$(pbpaste)]"
