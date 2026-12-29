source "$RUNNER_TEMP/passos/compilar.sh"; frente; fechar
diario() { log show --last ${1:-1m} --style compact --predicate 'subsystem == "app.neurolaudo.isixplugin"' 2>/dev/null | cut -c12-24,81-230 | tail -${2:-8}; }
abrir PL03261229; sleep 2
rato clique @620,700; sleep 0.4; teclar l; sleep 0.3
rato linha @722,836,722,864; sleep 0.3; rato linha @794,841,794,859; sleep 0.3; rato linha @866,836,866,864; sleep 0.3; rato linha @700,850,888,850; sleep 0.4
teclar g; sleep 1; foto c1; echo "CC: $(pbpaste)"
teclar n; sleep 0.2; teclar n; sleep 1.5; foto c2
menu "Plug-ins" "Outros|Others" "NeuroLaudo: ajuda"; sleep 1.5; foto c3; sete 53; sleep 0.5; foto c4
diario 2m 6; rato janelas | grep -v ' 1920x' | grep -i "neurolaudo\|ajuda\|painel\|camada [1-9]" | head
