banco() { rato janelas | grep "camada 0" | grep -v "^ |"; }
echo "== U com a frente na tela da esquerda"; rato clique @300,400; sleep 0.5; teclar u; sleep 12; banco; fotos duas-u
echo "== ⌘→ passa a série do par"; sete 124 "command down"; sleep 8; banco
echo "== U de novo"; teclar u; sleep 8; banco
echo "== U com a frente na tela da direita"; rato clique @2300,500; sleep 0.5; teclar u; sleep 12; banco; fotos duas-v
echo "== U de novo"; teclar u; sleep 8; banco
registro 2m | tail -14 | cut -c1-200
