telas() { osascript "$RUNNER_TEMP/telas.scpt.txt" | grep -v '^    \[missing\|^ *$'; }
permitir; sleep 2; foto semPergunta
teclar "Exames"; sleep 1; foto nome; rato tecla 36; sleep 3; foto criada; ls -d ~/Exames
rato clique @1390,598; sleep 2; foto aberta; for i in 1 2 3 4; do sleep 3; echo "-- $((i * 3)) s"; telas | head -16; done; foto depois
ls -la ~/Exames ~/Exames/* | head -30; ls -la ~/Documents
