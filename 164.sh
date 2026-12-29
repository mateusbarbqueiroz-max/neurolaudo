fechar_isix; pacs P7105 0.02; busca_automatica 20; abrir_isix_pref; echo "aberto às $(agora)"
for i in $(seq 1 45); do sleep 1; anotado 60s "busca automática" && break; done; sleep 6; echo "janelas: $(imagens) às $(agora)"; foto auto-lista; diario 2m 10
