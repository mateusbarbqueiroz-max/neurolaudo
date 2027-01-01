telas() { osascript "$RUNNER_TEMP/telas.scpt.txt" | grep -v '^    \[missing\|^ *$'; }
clicar_isix "Usar documentos"
for i in 1 2 3 4 5; do sleep 3; echo "-- $((i * 3)) s"; telas | head -24; foto depois$i; done
