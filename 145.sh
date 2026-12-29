EXE="$APP/Contents/MacOS/$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$APP/Contents/Info.plist")"
nohup "$EXE" -hideListenerError YES -moveToApplicationsFolderAlertSuppress YES -AppleLanguages '(pt-BR)' -AppleLocale pt_BR \
  -DATABASELOCATION 1 -DATABASELOCATIONURL "$BANCO" -DEFAULT_DATABASELOCATION 1 -DEFAULT_DATABASELOCATIONURL "$BANCO" \
  -AUTOCLEANINGSPACE NO -AUTOCLEANINGDATE NO -AUTOROUTINGACTIVATED NO -STORESCP YES \
  -publishDICOMBonjour NO -searchDICOMBonjour NO -checkForUpdatesPlugins NO -SUEnableAutomaticChecks NO -LinkSchemeSupport YES -httpXMLRPCServer NO \
  > "$RUNNER_TEMP/isix-saida.txt" 2>&1 &
sleep 9; frente; fechar
t=$SECONDS; link atual; for i in $(seq 1 60); do sleep 1; [ "$(imagens)" -ge 4 ] && break; done; echo "exame do PACS na tela: $(imagens) janelas em $((SECONDS - t)) s"; sleep 3; foto do-pacs
diario 2m 14; tail -5 "$RUNNER_TEMP/pacs-saida.txt" 2>/dev/null
