source "$RUNNER_TEMP/passos/compilar.sh"; frente
diario() { log show --last ${1:-1m} --style compact --predicate 'subsystem == "app.neurolaudo.isixplugin"' 2>/dev/null | cut -c12-24,81-230 | tail -${2:-8}; }
rato clique @345,200; sleep 0.3; teclar n; sleep 0.2; teclar o; sleep 0.8; rato clique @1610,739; sleep 0.6; teclar n; sleep 0.2; teclar n; sleep 0.6
rato clique @1300,800; sleep 0.4; menu "Visualizador 3D|3D Viewer" "MPR 3D|3D MPR"; sleep 6; foto m1; janelas | head -12
rato janelas | grep 'camada 0' | head -5
diario 1m 5
