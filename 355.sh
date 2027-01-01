banco() { rato janelas | grep "camada 0" | grep -v "^ |"; }
abrir PL05261229 6; sleep 4; frente
echo "== painel com imagens nas duas telas"; rato clique @2600,700; sleep 0.5; teclar n; sleep 0.3; teclar n; sleep 4; rato janelas | grep -v "^ |"
echo "== K abre o resto"; teclar k; sleep 9; banco; fotos duas-k
echo "== painel some"; teclar n; sleep 0.3; teclar n; sleep 3; banco
registro 1m | tail -6 | cut -c1-200
