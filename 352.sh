banco() { rato janelas | grep "camada 0" | grep -v "^ |"; }
echo "== painel (N N)"; frente; rato clique @2300,400; sleep 0.5; teclar n; sleep 0.3; teclar n; sleep 4; rato janelas | grep -v "^ |" | head -14
fotos painel
echo "== U"; rato clique @2300,400; sleep 0.5; teclar u; sleep 12; rato janelas | grep -v "^ |" | head -14
fotos u
echo "== U de novo"; teclar u; sleep 8; banco
echo "== painel some (N N)"; teclar n; sleep 0.3; teclar n; sleep 3; banco
echo "== G sem nada desenhado: onde sai o aviso"; rato clique @2300,400; sleep 0.4; teclar g; sleep 1; rato janelas | grep -v "camada 0"; fotos aviso
registro 2m | tail -12 | cut -c1-200
