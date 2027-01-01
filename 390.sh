telas() { osascript "$RUNNER_TEMP/telas.scpt.txt" | grep -v '^    \[missing\|^ *$'; }
osirix=com.rossetantoine.osirixmd
servidor() { echo "<dict><key>Activated</key><true/><key>AETitle</key><string>$1</string><key>Address</key><string>$2</string><key>Port</key><string>$3</string><key>Description</key><string>$4</string><key>QR</key><true/></dict>"; }
defaults write $osirix SERVERS -array "$(servidor PACSFALSO 127.0.0.1 11112 Hospital)"
defaults write $osirix AETITLE -string ISIXTESTE; defaults write $osirix AEPORT -string 11113
echo "== comando 2 com o IsiX aberto"; no_terminal 2 40
frente; sleep 1; teclar q "command down"; for i in $(seq 1 20); do pgrep -f "$PROCESSO" >/dev/null || break; sleep 0.5; done
pacs P7001 0.05; tail -2 "$RUNNER_TEMP/pacs.txt"
no_terminal 1 60; echo "-- na área de transferência: $(pbpaste | wc -l) linhas"
no_terminal 2 60
echo "== abrir e clicar no botão do PACS"; open "$APP"; sleep 8; t=$SECONDS
link atual; for i in $(seq 1 40); do [ "$(imagens)" -ge 1 ] && break; sleep 0.5; done; echo "primeira janela em $((SECONDS - t)) s"
sleep 14; foto botao; imagens; rato janelas | grep "camada 0" | grep -v "Terminal\|Finder" | cut -c1-110 | head -12; tail -4 "$RUNNER_TEMP/pacs.txt"
