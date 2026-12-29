ID=thalesmms.isis.workstation
args=(-hideListenerError YES -moveToApplicationsFolderAlertSuppress YES -AppleLanguages '(pt-BR)' -AppleLocale pt_BR -DATABASELOCATION 1 -DATABASELOCATIONURL "$BANCO" -DEFAULT_DATABASELOCATION 1 -DEFAULT_DATABASELOCATIONURL "$BANCO")
espera() { local i r="não apareceu"; for i in $(seq 1 24); do sleep 0.7; "$RUNNER_TEMP/todas" | grep -q "banco DB.*na tela 1" && { r="na tela em $i"; break; }; done; echo "$1: $r"; }
ls "$HOME/Library/Saved Application State" 2>/dev/null | head; ls -d "$HOME/Library/Daemon Containers"/*/Data/Library/"Saved Application State"/* 2>/dev/null | grep -i isis | sed "s|$HOME||" | head -3
fechar_isix; open -a "$APP" --args "${args[@]}" -ApplePersistenceIgnoreState YES; espera "sem restaurar as janelas da vez anterior"; sleep 3
fechar_isix; open -a "$APP" --args "${args[@]}"; espera "de novo, sem essa opção, depois de fechar com pkill"; sleep 3
osascript -e 'tell application "IsiX DICOM Viewer" to quit' >/dev/null 2>&1; sleep 4; fechar_isix; open -a "$APP" --args "${args[@]}"; espera "depois de sair pelo menu"
