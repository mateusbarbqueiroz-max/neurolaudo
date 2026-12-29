prova() { for i in 1 2 3; do sleep 2; echo "  $(foco) | $(rato janelas | head -2 | tr '\n' ';')"; done; }
fechar_isix; busca_automatica 0; abrir_isix_pref; echo "sem busca automática:"; prova
menu "Arquivo|File" "Mostrar janela do banco de dados|Show Database Window" >/dev/null; sleep 1
fechar_isix; busca_automatica 20; abrir_isix_pref; echo "com busca automática, nada novo no PACS:"; prova
menu "Arquivo|File" "Mostrar janela do banco de dados|Show Database Window" >/dev/null; sleep 1
fechar_isix; abrir_isix_pref; echo "de novo:"; prova
defaults read thalesmms.isis.workstation 2>/dev/null | grep -iE "window|visible|browser" | cut -c1-140 | head -20
