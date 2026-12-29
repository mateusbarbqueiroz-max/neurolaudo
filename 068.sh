source "$RUNNER_TEMP/passos/compilar.sh"; frente; fechar; sleep 31
agora() { python3 -c "import datetime; print(datetime.datetime.now().strftime('%H:%M:%S.%f')[:-3], end=' ')"; }
diario() { log show --last ${1:-1m} --style compact --predicate 'subsystem == "app.neurolaudo.isixplugin"' 2>/dev/null | cut -c12-24,81-230 | tail -${2:-8}; }
# Conta as séries numeradas (2 a 8) do exame de encéfalo à mostra.
conta() { for i in $(seq 1 $1); do sleep 0.4; agora; echo "$(rato janelas | grep -c '([2-8]).*camada 0') janelas"; done; }
abrir PL03261229; sleep 2; meio 794 348 4; sleep 1; abrir PL03260110 1; sleep 3; teclar u; sleep 4.5
abrir PL03260110 1; sleep 5; teclar n; sleep 0.5; foto b1; teclar z; sleep 0.8; foto b2; sleep 5; foto b3
diario 1m 7
