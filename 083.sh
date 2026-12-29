source "$RUNNER_TEMP/passos/compilar.sh"; permitir; sleep 1
defaults write com.apple.dock autohide -bool true; killall Dock
rm -rf "$EXAMES"; python "$RUNNER_TEMP/passos/make_worklist.py" "$EXAMES" 2>&1 | tail -1; ls "$EXAMES" | wc -l
frente; open -a "$APP" "$EXAMES"/*/; sleep 4; clicar_isix "Copiar links"; sleep 14; permitir
fechar; menu "Arquivo|File" "Mostrar janela do banco de dados|Show Database Window"; sleep 2; foto a
