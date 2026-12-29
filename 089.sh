source "$RUNNER_TEMP/passos/compilar.sh"; frente; fechar
agora() { python3 -c "import datetime; print(datetime.datetime.now().strftime('%H:%M:%S.%f')[:-3], end=' ')"; }
diario() { log show --last ${1:-1m} --style compact --predicate 'subsystem == "app.neurolaudo.isixplugin"' 2>/dev/null | cut -c12-24,81-230 | tail -${2:-8}; }
# Conta as séries numeradas (2 a 8) do exame de encéfalo à mostra.
conta() { for i in $(seq 1 $1); do sleep 0.4; agora; echo "$(rato janelas | grep -c '([2-8]).*camada 0') janelas"; done; }
abrir PL01261229; sleep 1.5; rato clique @1100,250; sleep 0.2; for i in $(seq 1 31); do rato tecla 124; done; meio 345 300 18; teclar l; sleep 0.2
rato linha @457,394,515,394 @486,372,486,416; sleep 0.2; rato clique @1100,250; sleep 0.3; rato linha @1379,335,1379,395; sleep 0.3
teclar g; sleep 0.8; foto p1; echo "G: $(pbpaste)"
teclar n; sleep 0.2; teclar h; sleep 0.8; foto p2; echo "H: $(pbpaste)"
teclar f; sleep 0.6; echo "F: $(pbpaste)"
rato clique @345,250; sleep 0.3; for i in 1 2 3 4 5; do rato tecla 123; done; teclar l; sleep 0.2; rato linha @569,170,569,480; sleep 0.2
teclar p; sleep 0.3; rato clique @590,330; sleep 0.4; foto p3; teclar g; sleep 0.8; foto p4; echo "LM: $(pbpaste)"
diario 2m 10
