cat >> "$RAIZ/mac/teste/passos.sh" <<'FIM'
abrir_isix_pref() {
  open -a "$APP" --args -hideListenerError YES -moveToApplicationsFolderAlertSuppress YES -AppleLanguages '(pt-BR)' -AppleLocale pt_BR \
    -DATABASELOCATION 1 -DATABASELOCATIONURL "$BANCO" -DEFAULT_DATABASELOCATION 1 -DEFAULT_DATABASELOCATIONURL "$BANCO" \
    -AUTOCLEANINGSPACE NO -AUTOCLEANINGDATE NO -AUTOROUTINGACTIVATED NO -STORESCP YES \
    -publishDICOMBonjour NO -searchDICOMBonjour NO -checkForUpdatesPlugins NO -SUEnableAutomaticChecks NO -LinkSchemeSupport YES -httpXMLRPCServer NO
  sleep 9; frente
}
FIM
source "$RAIZ/mac/teste/passos.sh"; fechar_isix; busca_automatica 20; abrir_isix_pref; rato janelas | head -3
rato clique @400,555; sleep 1; foto sel-antes; pacs P7108 0.02
for i in $(seq 1 45); do sleep 1; [ "$(registro 50s | grep -c 'fica na lista')" -ge 2 ] && break; done; sleep 4; foto sel-depois; echo "janelas: $(imagens)"; diario 1m 6
