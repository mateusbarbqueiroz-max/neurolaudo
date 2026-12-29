fechar; open -a "$APP" "$RUNNER_TEMP/grande"; sleep 4; clicar_isix "Copiar links"; sleep 25; permitir; fechar
menu "Arquivo|File" "Mostrar janela do banco de dados|Show Database Window" >/dev/null; sleep 1; foto lista
mem() { ps -o rss= -p $(pgrep -f "IsiX DICOM Viewer.app/Contents/MacOS/") | awk '{printf "%d MB\n", $1/1024}'; }
echo "memória antes: $(mem)"; t=$SECONDS; abrir PL12261229 7; echo "RM grande: $((SECONDS - t)) s, memória $(mem)"; foto rm; diario 1m 5
