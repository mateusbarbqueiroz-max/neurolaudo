args=(-moveToApplicationsFolderAlertSuppress YES -AppleLanguages '(pt-BR)' -AppleLocale pt_BR -DATABASELOCATION 1 -DATABASELOCATIONURL "$BANCO" -DEFAULT_DATABASELOCATION 1 -DEFAULT_DATABASELOCATIONURL "$BANCO")
espera() { local i r="não apareceu"; for i in $(seq 1 24); do sleep 0.7; "$RUNNER_TEMP/todas" | grep -q "banco DB.*na tela 1" && { r="na tela em $i"; break; }; done; echo "$1: $r"; }
for n in 1 2; do fechar_isix; open -a "$APP" --args "${args[@]}"; espera "sem hideListenerError, vez $n"; sleep 2; done
EXE="$APP/Contents/MacOS/$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$APP/Contents/Info.plist")"
fechar_isix; nohup "$EXE" "${args[@]}" > "$RUNNER_TEMP/isix-saida.txt" 2>&1 & 
espera "com nohup, sem hideListenerError"; foto nohup
