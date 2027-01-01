ms() { python3 -c 'import time; print(int(time.time()*1000))'; }
pid=$(pgrep -f "$PROCESSO" | head -1); aqui="$PWD"
fechar; sleep 1
(sudo sample "$pid" 7 1 -file "$aqui/amostra.txt" > sample.log 2>&1 &) ; sleep 1
t0=$(ms); open "isix://?methodName=DisplayStudy&AccessionNumber=PL03261229"
for i in $(seq 1 90); do n=$(imagens); [ "$n" -ge 1 ] && echo "$(( $(ms) - t0 )) ms: $n"; [ "$n" -ge 7 ] && break; done
sleep 9; tail -3 sample.log; sudo chown "$(id -u)" amostra.txt; ls -la amostra.txt; wc -l amostra.txt
fechar
