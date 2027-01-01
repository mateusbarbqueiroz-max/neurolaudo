ms() { python3 -c 'import time; print(int(time.time()*1000))'; }
pid=$(pgrep -f "$PROCESSO" | head -1)
fechar
(sample "$pid" 7 1 -mayDie -file "$PWD/amostra.txt" >/dev/null 2>&1 &) ; sleep 0.7
t0=$(ms); open "isix://?methodName=DisplayStudy&AccessionNumber=PL03261229"
for i in $(seq 1 60); do n=$(imagens); echo "$(( $(ms) - t0 )) ms: $n"; [ "$n" -ge 7 ] && break; done
sleep 5; ls -la amostra.txt; wc -l amostra.txt
# Só a linha principal, até a profundidade em que se vê quem gasta.
awk '/Thread_.*DispatchQueue_1: com.apple.main-thread/{p=1} /^ *[0-9]+ Thread_/ && !/main-thread/{p=0} p' amostra.txt | cut -c1-230 | awk '{ match($0, /[0-9]+ /); n = substr($0, RSTART, RLENGTH) + 0; if (n >= 60) print }' | head -400 > principal.txt; wc -l principal.txt
fechar
