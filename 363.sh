janelas() { rato janelas | grep "camada 0" | grep -v "^ |" | cut -c1-110; }
echo "== agora"; janelas; diario 2m | tail -4
seguir() { local antes="" p; for i in $(seq 1 $1); do p="$(janelas)"; [ "$p" = "$antes" ] || { echo "-- $(agora)"; echo "$p" | head -4; antes="$p"; }; sleep 0.15; done; }
echo "== U entra"; agora; teclar u; seguir 45
echo "== U sai"; agora; teclar u; seguir 60
echo "== no fim"; janelas; diario 1m | tail -8
