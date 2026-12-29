source "$RUNNER_TEMP/passos/compilar.sh"; frente
agora() { python3 -c "import datetime; print(datetime.datetime.now().strftime('%H:%M:%S.%f')[:-3], end=' ')"; }
diario() { log show --last ${1:-1m} --style compact --predicate 'subsystem == "app.neurolaudo.isixplugin"' 2>/dev/null | cut -c12-24,81-230 | tail -${2:-8}; }
# Conta as séries numeradas (2 a 8) do exame de encéfalo à mostra.
conta() { for i in $(seq 1 $1); do sleep 0.4; agora; echo "$(rato janelas | grep -c '([2-8]).*camada 0') janelas"; done; }
abrir PL03260110 1; sleep 5; foto b1; rato janelas | grep 'camada 0' | grep -v '^ |\|^banco'
teclar n; sleep 0.2; teclar z; sleep 7; foto b2; rato janelas | grep 'camada 0' | grep -v '^ |\|^banco'
teclar n; sleep 0.2; teclar z; sleep 6; foto b3; rato janelas | grep 'camada 0' | grep -c '([2-8])'
abrir PL01261229; sleep 3; foto b4; teclar n; sleep 0.2; teclar z; sleep 6; foto b5
diario 2m 12
