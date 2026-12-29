source "$RUNNER_TEMP/passos/compilar.sh"; frente; fechar; sleep 31
agora() { python3 -c "import datetime; print(datetime.datetime.now().strftime('%H:%M:%S.%f')[:-3], end=' ')"; }
PID=$(pgrep -f "IsiX DICOM Viewer.app/Contents/MacOS/" | head -1); L0=$(wc -l < "$RUNNER_TEMP/isix-saida.txt")
( sample $PID 9 2 -mayDie -file "$PWD/amostra.txt" >/dev/null 2>&1 ) &
sleep 1.2; agora; echo "link"; open "isix://?methodName=DisplayStudy&AccessionNumber=PL03261229"
for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14; do sleep 0.4; agora; echo "$(rato janelas | grep -c '(\([2-8]\)).*camada 0') janelas"; done; wait
tail -n +$L0 "$RUNNER_TEMP/isix-saida.txt" | cut -c12-190 | grep -v "^$" | head -40
log show --last 1m --style compact --predicate 'subsystem == "app.neurolaudo.isixplugin"' 2>/dev/null | cut -c12-24,60-200 | tail -5
top -l 2 -n 6 -o cpu -stats pid,command,cpu,mem 2>/dev/null | tail -7
