fechar
for p in rm-grande angio-tc-grande rm-encefalo rm-encefalo-anterior; do echo "$p: $(find "$EXAMES/$p" -name '*.dcm' | wc -l) imagens, $(du -sh "$EXAMES/$p" | cut -f1)"; done
t=$SECONDS; open -a "$APP" "$EXAMES"/*/; sleep 3
osascript "$RUNNER_TEMP/telas.scpt.txt" | grep -v '^    \[missing\|^ *$' | grep -v "Terminal\|runner" | head -20; foto importar
clicar_isix "Copiar arquivos" ; sleep 2; clicar_isix "Copiar links"
sleep 40; foto importado; echo "importação: $((SECONDS - t)) s"; top -l 1 -n 6 -o mem | tail -7
