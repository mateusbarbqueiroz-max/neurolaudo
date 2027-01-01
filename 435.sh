telas() { osascript "$RUNNER_TEMP/telas.scpt.txt" | grep -v '^    \[missing\|^ *$'; }
clicar_isix "Sim"; sleep 5; telas | head -12
echo "== fechar"; frente; sleep 1; teclar q "command down"; for i in $(seq 1 40); do pgrep -f "$PROCESSO" >/dev/null || break; sleep 0.5; done; pgrep -fl "$PROCESSO" || echo "IsiX fechado"
no_terminal 4 90; foto terminal
echo "== abrir de novo"; open "/Applications/IsiX DICOM Viewer.app"; for i in $(seq 1 40); do telas | grep -q "Exames DB" && break; sleep 2; done; echo "aberto em $((i * 2)) s"; sleep 6; telas | head -20; foto reaberto
ls ~/Exames ~/Documents
