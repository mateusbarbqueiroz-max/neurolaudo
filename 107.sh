source "$RUNNER_TEMP/passos/compilar.sh"; frente; foto t0
painel() { rato janelas | grep -c "^NeuroLaudo |"; }
python3 -c "import time; print('antes', time.strftime('%H:%M:%S'))"; echo "painel: $(painel)"
rato clique @735,45; for i in 1 2 3 4 5 6; do sleep 0.4; echo -n "$(painel) "; done; echo; foto t1
rato clique @735,45; for i in 1 2 3 4 5 6; do sleep 0.4; echo -n "$(painel) "; done; echo; foto t2
rato clique @735,45; for i in 1 2 3 4 5 6; do sleep 0.4; echo -n "$(painel) "; done; echo
log show --last 1m --style compact --predicate 'subsystem == "app.neurolaudo.isixplugin"' 2>/dev/null | cut -c12-24,81-190 | tail -5
