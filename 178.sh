rato janelas | head -3; frente; teclar w "command down"; sleep 1.5; rato janelas | head -3; pacs P7112 0.01
for i in $(seq 1 45); do sleep 1; [ "$(registro 50s | grep -c 'fica na lista')" -ge 2 ] && break; done
echo "com a janela fechada, $i s depois: $(registro 50s | grep -c 'fica na lista') exame(s) recebido(s)"; foto fechada
