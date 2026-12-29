janelas | head -30; pgrep -fl "IsiX DICOM Viewer.app/Contents/MacOS/" | cut -c1-200 | head -3; tail -5 "$RUNNER_TEMP/isix-saida.txt" | cut -c1-300; ls "$BANCO" | head; registro 3m | tail -5
