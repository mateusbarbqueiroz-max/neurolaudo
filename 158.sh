cat >> "$RAIZ/mac/teste/passos.sh" <<'FIM'
# Abre o IsiX com os servidores das preferências (os copiados do "OsiriX" de mentira).
abrir_isix_pref() {
  local EXE; EXE="$APP/Contents/MacOS/$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$APP/Contents/Info.plist")"
  nohup "$EXE" -hideListenerError YES -moveToApplicationsFolderAlertSuppress YES -AppleLanguages '(pt-BR)' -AppleLocale pt_BR \
    -DATABASELOCATION 1 -DATABASELOCATIONURL "$BANCO" -DEFAULT_DATABASELOCATION 1 -DEFAULT_DATABASELOCATIONURL "$BANCO" \
    -AUTOCLEANINGSPACE NO -AUTOCLEANINGDATE NO -AUTOROUTINGACTIVATED NO -STORESCP YES \
    -publishDICOMBonjour NO -searchDICOMBonjour NO -checkForUpdatesPlugins NO -SUEnableAutomaticChecks NO -LinkSchemeSupport YES -httpXMLRPCServer NO \
    > "$RUNNER_TEMP/isix-saida.txt" 2>&1 &
  sleep 9; frente
}
# busca_automatica SEGUNDOS: uma consulta automática no PACS de teste, RM e TC, com recuperação e um exame anterior.
busca_automatica() {
  defaults export thalesmms.isis.workstation "$RUNNER_TEMP/pref.plist"
  python3 - "$RUNNER_TEMP/pref.plist" "$1" <<'PY'
import plistlib, sys
f, s = sys.argv[1], int(sys.argv[2]); d = plistlib.load(open(f, "rb"))
d["savedAutoDICOMQuerySettingsArray"] = [{"instanceName": "Exames de hoje", "DICOMNodes": ["127.0.0.1:11112"], "DICOMNodesAETitle": ["PACSFALSO"],
    "dateFilterMatrix": 0, "birthdateFilterMatrix": 0, "PatientModeMatrix": 0, "modalityStrings": ["MR", "CT"], "autoRefreshQueryResults": -s,
    "autoRetrieving": True, "NumberOfPreviousStudyToRetrieve": 1, "retrieveSameModality": True, "retrieveSameDescription": False}] if s else []
d["restartAutoQueryAndRetrieve"] = bool(s); d["autoRetrieving"] = bool(s)
plistlib.dump(d, open(f, "wb"))
PY
  defaults import thalesmms.isis.workstation "$RUNNER_TEMP/pref.plist"
}
FIM
source "$RAIZ/mac/teste/passos.sh"
fechar_isix; pacs P7103 0.02; busca_automatica 20; abrir_isix_pref; foto auto-0
for i in $(seq 1 50); do sleep 1; [ "$(imagens)" -gt 0 ] && break; done; echo "janelas: $(imagens) às $(agora)"; sleep 8; foto auto-1; rato janelas | head -5; diario 2m 12; tail -4 "$RUNNER_TEMP/pacs.txt" | cut -c1-160
