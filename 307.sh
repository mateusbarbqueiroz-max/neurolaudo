(cd "$RAIZ" && nohup python3 engine/scripts/make_worklist.py "$RUNNER_TEMP/grande" rm-grande > "$RUNNER_TEMP/grande.txt" 2>&1 &)
fechar; renovar
abrir PL13261229 5; sleep 2
read X Y L A <<< "$(janela t2_tse_tra)"
rato clique "@$((X + L / 2)),$((Y + A - 100))"; sleep 1
rato clique "@$((X + 5 + (L - 12) * 13 / 19)),$((Y + 39))"; sleep 1.5; foto x0
read X Y L A <<< "$(janela t2_tirm_sag)"
rato clique "@$((X + L / 2)),$((Y + A - 60))"; sleep 1
rato clique @50,772; sleep 4; foto x1
rato clique @50,525; sleep 4; foto x2
rato clique @50,655; sleep 4; foto x3
diario 1m 60
echo "--- todas as janelas: ⌘→ e ⌘← do IsiX"
osascript -e 'tell application "System Events" to key code 124 using command down'; sleep 7; foto w1
osascript -e 'tell application "System Events" to key code 123 using command down'; sleep 7; foto w2
diario 18s 40
