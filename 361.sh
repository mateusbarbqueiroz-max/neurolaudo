renovar 2>&1 | tail -3
janelas() { rato janelas | grep "camada 0" | grep -v "^ |" | cut -c1-110; }
segue() { local antes="" p; for i in $(seq 1 $1); do p="$(rato janelas | grep "camada 0" | grep -v "^ |" | head -1 | cut -d'|' -f1)"; [ "$p" = "$antes" ] || { echo "$(agora) $p"; antes="$p"; }; sleep 0.12; done; }
echo "== abrir"; (abrir PL03261229 6 > /dev/null 2>&1 &); segue 120; janelas
echo "== U com a FLAIR (esquerda) ativa, sem clicar"; teclar u; segue 60; janelas
echo "== U sai"; teclar u; segue 45; janelas
echo "== clique na SWI ou T2 (direita) e U"; rato clique @2300,500; segue 6; teclar u; segue 60; janelas
echo "== U sai"; teclar u; segue 45; janelas
diario 2m | grep -a "compara\|protocolo" | tail -14
