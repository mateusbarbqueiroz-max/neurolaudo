ms() { python3 -c 'import time; print(int(time.time()*1000))'; }
# Abre por link e mede: a primeira imagem na tela e a última janela no lugar.
medir() {
  local t0 p="" u="" n=0 m q=0 i; t0=$(ms); open "isix://?methodName=DisplayStudy&AccessionNumber=$1"
  for i in $(seq 1 200); do m=$(imagens); [ -z "$p" ] && [ "$m" -ge 1 ] && p=$(( $(ms) - t0 )); [ "$m" != "$n" ] && { n=$m; u=$(( $(ms) - t0 )); q=0; }; q=$((q + 1)); [ "$n" -ge "$2" ] && [ $q -gt 12 ] && break; done
  echo "$1: primeira janela em $p ms, $n janelas em $u ms"
}
sysctl -n machdep.cpu.brand_string hw.ncpu
for v in 1 2; do medir PL12261229 7; fechar; done
medir PL12261229 7; frente; sleep 1; foto rmgrande; fechar
for v in 1 2; do medir PL11261229 1; sleep 2; echo "depois: $(imagens) janelas"; fechar; done
medir PL11261229 1; sleep 2; foto angio; rato janelas | grep "camada 0" | grep -v "Terminal\|Finder" | cut -c1-100 | head -8; fechar
for v in 1 2; do medir PL03261229 7; fechar; done
ps -o rss= -p "$(pgrep -f "$PROCESSO" | head -1)" | awk '{print "memória do IsiX: " int($1/1024) " MB"}'
diario 3m 30
