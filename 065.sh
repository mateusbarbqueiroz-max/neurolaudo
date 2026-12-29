source "$RUNNER_TEMP/passos/compilar.sh"; renovar
agora() { python3 -c "import datetime; print(datetime.datetime.now().strftime('%H:%M:%S.%f')[:-3], end=' ')"; }
diario() { log show --last ${1:-1m} --style compact --predicate 'subsystem == "app.neurolaudo.isixplugin"' 2>/dev/null | cut -c12-24,81-230 | tail -${2:-8}; }
# Conta as séries numeradas (2 a 8) do exame de encéfalo à mostra.
conta() { for i in $(seq 1 $1); do sleep 0.4; agora; echo "$(rato janelas | grep -c '([2-8]).*camada 0') janelas"; done; }
permitir; agora; echo link; open "isix://?methodName=DisplayStudy&AccessionNumber=PL03261229"; conta 9; sleep 1.5; foto a1; rato janelas | grep 'camada 0' | head -9
meio 344 348 7; meio 794 348 4; sleep 0.5; foto a2; agora; echo "anterior"; abrir PL03260110 1; sleep 3; foto a3; diario 1m 22
