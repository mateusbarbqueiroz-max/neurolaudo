renovar 2>&1 | tail -3
janelas() { rato janelas | grep "camada 0" | grep -v "^ |" | cut -c1-110; }
seguir() { local antes="" p; for i in $(seq 1 $1); do p="$(janelas)"; [ "$p" = "$antes" ] || { echo "-- $(agora)"; echo "$p" | head -3; antes="$p"; }; sleep 0.15; done; }
abrir PL03261229 6; sleep 4; janelas | head -3
echo "== U entra"; agora; teclar u; seguir 55
echo "== U sai"; agora; teclar u; seguir 55
echo "== U na T2 do outro monitor"; rato clique @3700,500; sleep 1; agora; teclar u; seguir 55
echo "== U sai"; agora; teclar u; seguir 55
echo "== no fim"; janelas; diario 2m | grep -a "compar" | tail -12
