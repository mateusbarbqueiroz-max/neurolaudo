source "$RUNNER_TEMP/passos/compilar.sh"; rato tecla 53; sleep 0.5; renovar
agora() { python3 -c "import datetime; print(datetime.datetime.now().strftime('%H:%M:%S.%f')[:-3], end=' ')"; }
diario() { log show --last ${1:-1m} --style compact --predicate 'subsystem == "app.neurolaudo.isixplugin"' 2>/dev/null | cut -c12-24,81-230 | tail -${2:-8}; }
# Conta as séries numeradas (2 a 8) do exame de encéfalo à mostra.
conta() { for i in $(seq 1 $1); do sleep 0.4; agora; echo "$(rato janelas | grep -c '([2-8]).*camada 0') janelas"; done; }
abrir PL01261229; sleep 2.5; meio 569 324 6; sleep 0.5
teclar n; sleep 0.2; teclar x; sleep 1; teclar n; sleep 0.2; teclar x; sleep 2
frente; sleep 1; teclar z "control down, option down"; sleep 4; foto a4
teclar u "control down, option down"; sleep 4; foto a5
teclar u "control down, option down"; sleep 4; foto a6
fechar; frente; sleep 1; teclar k "control down, option down"; sleep 5; foto a7
diario 1m 14
