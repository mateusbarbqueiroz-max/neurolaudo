primeira() { rato janelas | grep "camada 0" | grep -v "^ |" | head -1 | cut -d'|' -f1; }
segue() { local antes="" p; for i in $(seq 1 $1); do p="$(primeira)"; [ "$p" = "$antes" ] || { echo "$(agora) $p"; antes="$p"; }; sleep 0.12; done; }
fechar; sleep 2; frente
echo "== abrindo"; (abrir PL03261229 6 > /dev/null 2>&1 &); segue 110
echo "== clique na T2 (direita)"; rato clique @2300,500; segue 12
echo "== clique na FLAIR (esquerda) e U"; rato clique @300,400; segue 6; teclar u; segue 60
diario 1m | tail -14
