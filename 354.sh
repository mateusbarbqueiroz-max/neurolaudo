banco() { rato janelas | grep "camada 0" | grep -v "^ |"; }
fechar; sleep 3
for a in PL03261229 PL04261229 PL01261229; do
  echo "== $a"; t0=$SECONDS; abrir $a 6; sleep 4; echo "$((SECONDS - t0)) s"; banco
  registro 1m | grep -v "^comparação" | tail -5 | cut -c1-200; fechar; sleep 3
done
