telas() { osascript "$RUNNER_TEMP/telas.scpt.txt" | grep -v '^    \[missing\|^ *$'; }
P=$(pgrep -f "$PROCESSO" | head -1); m() { ps -o rss= -p "$P" | awk '{printf "%d MB", $1/1024}'; }
echo "aberto: $(m)"; fechar; for i in 1 5 10; do sleep $i; echo "-- fechado, $i s: $(m) | na tela: $(rato janelas | grep -v "Terminal\|Finder" | grep -c "camada 0") | acessibilidade: $(telas | grep -c '^IsiX')"; done; telas | head -12
for v in 1 2 3; do link atual; sleep 12; echo "volta $v aberto: $(m), janelas $(imagens)"; fechar; sleep 4; echo "volta $v fechado: $(m) | acessibilidade: $(telas | grep -c '^IsiX')"; done
telas | head -12
sudo heap "$P" 2>/dev/null | grep -iE "ViewerController|DCMView|DCMPix|OSIWindow" | head -12
