ID=thalesmms.isis.workstation
PLUG="$(find "$HOME/Library/Application Support" -maxdepth 4 -name 'NeuroLaudo.isixplugin' 2>/dev/null | head -1)"; echo "complemento: ${PLUG#$HOME}"
args=(-hideListenerError YES -moveToApplicationsFolderAlertSuppress YES -AppleLanguages '(pt-BR)' -AppleLocale pt_BR -DATABASELOCATION 1 -DATABASELOCATIONURL "$BANCO" -DEFAULT_DATABASELOCATION 1 -DEFAULT_DATABASELOCATIONURL "$BANCO")
sair() { if [ "$1" = quit ]; then osascript -e 'tell application "IsiX DICOM Viewer" to quit' >/dev/null 2>&1; for i in $(seq 1 24); do pgrep -f "$PROCESSO" >/dev/null || return 0; sleep 0.5; done; echo "   (não saiu com quit)"; fi; fechar_isix; }
prova() { # nome, jeito de fechar antes
  sair "$2"; open -a "$APP" --args "${args[@]}"; local i r="não apareceu"
  for i in $(seq 1 26); do sleep 0.7; "$RUNNER_TEMP/todas" | grep -q "banco DB.*na tela 1" && { r="na tela em $i"; break; }; done
  echo "$1, fechado por $2: $r | avisos: $(log show --last 25s --style compact --predicate 'process == "IsiX DICOM Viewer" AND eventMessage CONTAINS "the window of the launch"' 2>/dev/null | grep -c 'shown now')"
}
prova "com o complemento" pkill; prova "com o complemento" quit; prova "com o complemento" quit
mv "$PLUG" "$RUNNER_TEMP/guardado.isixplugin"
prova "sem o complemento" pkill; prova "sem o complemento" quit; prova "sem o complemento" quit
mv "$RUNNER_TEMP/guardado.isixplugin" "$PLUG"; ls -d "$PLUG" | sed "s|$HOME||"
