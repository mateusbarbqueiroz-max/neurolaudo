for k in HidesDatabaseWindowWhileReading DBWindowFrame DatabaseScreen DatabaseScreenPlace; do echo "$k = $(defaults read thalesmms.isis.workstation $k 2>/dev/null)"; done
defaults read com.apple.WindowManager 2>/dev/null | head -20
foto t0; frente; sleep 1; echo "1 $(rato janelas | head -2 | tr '\n' ';')"
fechar_isix; echo "2 $(foco)"; open -a "$APP" --args -moveToApplicationsFolderAlertSuppress YES -AppleLanguages '(pt-BR)' -DATABASELOCATION 1 -DATABASELOCATIONURL "$BANCO" -DEFAULT_DATABASELOCATION 1 -DEFAULT_DATABASELOCATIONURL "$BANCO"
for i in $(seq 1 16); do sleep 0.8; echo "$(agora) $(foco) | $(rato janelas | head -2 | tr '\n' ';')"; done
