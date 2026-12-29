ID=thalesmms.isis.workstation
args=(-hideListenerError YES -moveToApplicationsFolderAlertSuppress YES -AppleLanguages '(pt-BR)' -AppleLocale pt_BR -DATABASELOCATION 1 -DATABASELOCATIONURL "$BANCO" -DEFAULT_DATABASELOCATION 1 -DEFAULT_DATABASELOCATIONURL "$BANCO")
prova() { fechar_isix; open -a "$APP" --args "${args[@]}"; local i r="não apareceu"
  for i in $(seq 1 24); do sleep 0.7; "$RUNNER_TEMP/todas" | grep -q "banco DB.*na tela 1" && { r="na tela em $i"; break; }; done; echo "$1: $r"; }
echo "acessibilidade agora:"; osascript -e 'tell application "System Events" to tell (first process whose name contains "IsiX") to get {name, position, size, value of attribute "AXMinimized"} of windows' 2>&1 | head -3
defaults read com.apple.WindowManager 2>/dev/null | head -12; defaults read $ID isQueryWindowVisible 2>&1 | tail -1
prova "como estava"
defaults delete $ID restartAutoQueryAndRetrieve 2>/dev/null; prova "sem a chave da busca automática"
killall WindowManager Dock 2>/dev/null; sleep 4; prova "depois de reiniciar o Dock"; foto depois-dock
