telas() { osascript "$RUNNER_TEMP/telas.scpt.txt" | grep -v '^    \[missing\|^ *$'; }
clicar_isix "Sim"; sleep 6; echo "-- depois do Sim"; telas | head -20; foto lista
guia | cut -c1-120
no_terminal 5 60; foto terminal1
echo "== fechar o IsiX pelo menu"; frente; sleep 1; teclar q "command down"; for i in $(seq 1 20); do pgrep -f "$PROCESSO" >/dev/null || break; sleep 0.5; done; pgrep -fl "$PROCESSO" || echo "IsiX fechado"; telas | head
no_terminal 5 90; foto terminal2
ls "$HOME/Library/Application Support/IsiX/Plugins"; xattr -lr "$HOME/Library/Application Support/IsiX/Plugins" | head -4
