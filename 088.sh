source "$RUNNER_TEMP/passos/compilar.sh"; frente; fechar
agora() { python3 -c "import datetime; print(datetime.datetime.now().strftime('%H:%M:%S.%f')[:-3], end=' ')"; }
diario() { log show --last ${1:-1m} --style compact --predicate 'subsystem == "app.neurolaudo.isixplugin"' 2>/dev/null | cut -c12-24,81-230 | tail -${2:-8}; }
# Conta as séries numeradas (2 a 8) do exame de encéfalo à mostra.
conta() { for i in $(seq 1 $1); do sleep 0.4; agora; echo "$(rato janelas | grep -c '([2-8]).*camada 0') janelas"; done; }
abrir PL03261229; sleep 2; foto n0
rato clique @1700,300; sleep 0.4; teclar w "command down"; sleep 1.5; foto n1
teclar n; sleep 0.2; teclar o; sleep 1.2; foto n2
fechar; abrir PL03261229; sleep 2; foto n3; teclar k; sleep 3; foto n4
teclar n; sleep 0.2; teclar o; sleep 1.2; foto n5; fechar; abrir PL03261229; sleep 2; foto n6
diario 2m 14
