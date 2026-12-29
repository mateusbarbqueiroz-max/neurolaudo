source "$RUNNER_TEMP/passos/compilar.sh"; frente; fechar; sleep 31
abrir PL03261229; sleep 3; meio 344 348 7; meio 794 348 4; sleep 1
abrir PL03260110 1; sleep 5
PID=$(pgrep -f "IsiX DICOM Viewer.app/Contents/MacOS/" | head -1)
sample $PID 8 1 -mayDie -file "$PWD/amostra.txt" >/dev/null 2>&1 &
sleep 0.8; python3 -c "import datetime; print('U em', datetime.datetime.now().strftime('%H:%M:%S.%f')[:-3])"; teclar u
for i in 1 2 3 4 5 6 7 8; do sleep 0.8; python3 -c "import datetime; print(datetime.datetime.now().strftime('%H:%M:%S.%f')[:-3], end=' ')"; echo "$(imagens) janelas"; done; foto g1; wait
log show --last 1m --style compact --predicate 'subsystem == "app.neurolaudo.isixplugin"' 2>/dev/null | cut -c12-24,60-200 | tail -8
