P=$(pgrep -f "IsiX DICOM Viewer.app/Contents/MacOS/"); sample $P 2 -file am.txt >/dev/null 2>&1; grep -n "com.apple.main-thread" -A60 am.txt | cut -c1-170 | awk 'NR%2==1' | head -45
echo ---; menu "Arquivo|File" "Mostrar janela do banco de dados|Show Database Window"; sleep 3; janelas; rato janelas | head; tail -5 "$RUNNER_TEMP/isix-saida.txt" | cut -c1-200; foto lista
