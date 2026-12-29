mem() { ps -o rss= -p $(pgrep -f "IsiX DICOM Viewer.app/Contents/MacOS/") | awk '{printf "%d MB\n", $1/1024}'; }
fechar; sleep 1; echo "memória fechado: $(mem)"; echo "link às $(agora)"; abrir PL11261229 3; echo "parado às $(agora), memória $(mem)"; foto angio; rato janelas | grep "camada 0" | head -8
rato clique @400,400; sleep 0.3; echo "U às $(agora)"; teclar u; for i in $(seq 1 20); do sleep 1; anotado 20s "mesmo nível\|comparação: " && break; done; sleep 3; foto angio-u; echo "memória com o anterior: $(mem)"; diario 1m 6; uptime
