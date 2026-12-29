source "$RUNNER_TEMP/passos/compilar.sh"
pkill -x "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$APP/Contents/Info.plist")"; sleep 3; echo "BANCO=$BANCO"; mv "$BANCO" "$BANCO.antigo"; mkdir -p "$BANCO"; mv "$EXAMES" "$EXAMES.antigo"; mv "$EXAMES.novo" "$EXAMES"
bash "$RUNNER_TEMP/abrir.sh"; sleep 8; permitir; open -a "$APP" "$EXAMES"/*/; sleep 4; clicar_isix "Copiar links"; sleep 14
frente; fechar_tudo; sleep 1; menu "Arquivo|File" "Mostrar janela do banco de dados|Show Database Window"; sleep 2; foto a; rato janelas; registro 1m | tail -3
