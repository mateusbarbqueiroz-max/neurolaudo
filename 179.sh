ID=thalesmms.isis.workstation
vigia() { local i a b=""; for i in $(seq 1 "$1"); do a="$(rato janelas | head -2 | tr '\n' ';')"; [ "$a" != "$b" ] && echo "   $i: $a"; b="$a"; sleep 0.7; done; }
args=(-hideListenerError YES -moveToApplicationsFolderAlertSuppress YES -AppleLanguages '(pt-BR)' -AppleLocale pt_BR -DATABASELOCATION 1 -DATABASELOCATIONURL "$BANCO" -DEFAULT_DATABASELOCATION 1 -DEFAULT_DATABASELOCATIONURL "$BANCO")
fechar_isix; echo "A: busca ligada, janela de busca nunca aberta"; busca_automatica 0; open -a "$APP" --args "${args[@]}"; vigia 18
fechar_isix; echo "B: igual, outra vez"; open -a "$APP" --args "${args[@]}"; vigia 18
