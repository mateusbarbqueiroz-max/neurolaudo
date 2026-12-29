rato telas
for r in 1920x1080 1680x1050 1600x900 1440x900 1280x800; do if rato resolucao $r | grep -q "troca: 0"; then echo "tela agora: $r"; break; fi; done
cd "$RAIZ"
mkdir -p "$RUNNER_TEMP/pacs1"
nohup python engine/scripts/fake_pacs.py "$EXAMES/tc-cranio" --ae PACSFALSO --porta 11112 --destino ISIXTESTE=127.0.0.1:11113 > "$RUNNER_TEMP/pacs.txt" 2>&1 &
cat > "$RUNNER_TEMP/abrir.sh" <<'F'
EXE="$APP/Contents/MacOS/$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$APP/Contents/Info.plist")"
nohup "$EXE" -hideListenerError YES -moveToApplicationsFolderAlertSuppress YES -AppleLanguages '(pt-BR)' -AppleLocale pt_BR \
  -DATABASELOCATION 1 -DATABASELOCATIONURL "$BANCO" -DEFAULT_DATABASELOCATION 1 -DEFAULT_DATABASELOCATIONURL "$BANCO" \
  -AUTOCLEANINGSPACE NO -AUTOCLEANINGDATE NO -AUTOROUTINGACTIVATED NO -STORESCP YES -AETITLE ISIXTESTE -AEPORT 11113 \
  -SERVERS '({Activated = 1; AETitle = PACSFALSO; Address = "127.0.0.1"; Port = 11112; Description = "PACS de teste"; QR = 1; Send = 1; retrieveMode = 0; TransferSyntax = 0;})' \
  -publishDICOMBonjour NO -searchDICOMBonjour NO -checkForUpdatesPlugins NO -SUEnableAutomaticChecks NO -LinkSchemeSupport YES -httpXMLRPCServer NO $* \
  > "$RUNNER_TEMP/isix-saida.txt" 2>&1 &
F
bash "$RUNNER_TEMP/abrir.sh"
sleep 20; permitir; sleep 3; frente; sleep 3
cd - >/dev/null
janelas; menus; foto 1
