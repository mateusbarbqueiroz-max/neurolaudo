fechar_isix; pacs P7111 0.01; busca_automatica 20; defaults write thalesmms.isis.workstation restartAutoQueryAndRetrieve -bool NO; abrir_isix_pref; sleep 28
echo "sem abrir a janela, 37 s depois: $(registro 60s | grep -c 'transferência acabou') exame(s) recebido(s)"
menu "Rede|Network" "Janela de consulta/recuperação automática..."; sleep 3; foto auto-aberta
for i in $(seq 1 40); do sleep 1; [ "$(registro 45s | grep -c 'transferência acabou')" -ge 2 ] && break; done
echo "com a janela aberta, $i s depois: $(registro 45s | grep -c 'transferência acabou') exame(s) recebido(s)"; diario 45s 6; foto auto-depois
