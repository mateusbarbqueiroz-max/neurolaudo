source "$RUNNER_TEMP/passos/compilar.sh"
agora() { python3 -c "import datetime; print(datetime.datetime.now().strftime('%H:%M:%S.%f')[:-3], end=' ')"; }
diario() { log show --last ${1:-1m} --style compact --predicate 'subsystem == "app.neurolaudo.isixplugin"' 2>/dev/null | cut -c12-24,81-230 | tail -${2:-8}; }
# Conta as séries numeradas (2 a 8) do exame de encéfalo à mostra.
conta() { for i in $(seq 1 $1); do sleep 0.4; agora; echo "$(rato janelas | grep -c '([2-8]).*camada 0') janelas"; done; }
pgrep -fl "IsiX DICOM Viewer.app/Contents/MacOS/" | cut -c1-90; diario 3m 5; tail -30 "$RUNNER_TEMP/isix-saida.txt" | cut -c1-260; ls -t ~/Library/Logs/DiagnosticReports | head -5; ls -t "$HOME/Library/Application Support/IsiX" 2>/dev/null | head
