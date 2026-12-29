P0="$HOME/Library/Application Support/IsiX/Plugins/NeuroLaudo.isixplugin"
fechar_isix; busca_automatica 0; mv "$P0" "$RUNNER_TEMP/fora.isixplugin"; abrir_isix_pref 2>/dev/null; echo "SEM o NeuroLaudo: $(foco) | $(rato janelas | head -2 | tr '\n' ';')"; sleep 4; echo "SEM o NeuroLaudo: $(rato janelas | head -2 | tr '\n' ';')"; foto sem-neurolaudo
fechar_isix; mv "$RUNNER_TEMP/fora.isixplugin" "$P0"; abrir_isix_pref 2>/dev/null; sleep 4; echo "COM o NeuroLaudo: $(rato janelas | head -2 | tr '\n' ';')"
defaults read thalesmms.isis.workstation 2>/dev/null | grep -iE "DatabaseWindow|HideDatabase|hidden" | cut -c1-140 | head
