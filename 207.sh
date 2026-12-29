le() { local i; for i in $(seq 1 45); do sleep 0.6; [ "$(imagens)" -ge "$1" ] && break; done; sleep 2.5; echo "$2: $(imagens) janelas às $(agora)"; }
fechar; fechar_isix; busca_automatica 12; pacs P8001 0.01; abrir_isix pref; echo "aberto às $(agora)"; sleep 22
echo "a busca automática trouxe, sem botão: $(imagens) janelas na tela"; tail -4 "$RUNNER_TEMP/pacs.txt" | cut -c1-150
echo "botão às $(agora)"; link atual; le 6 "botão no exame que a busca já trouxe"; foto q-atual
diario 90s 12
