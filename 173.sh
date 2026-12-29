sete 36; sleep 4; echo "aberto: $(imagens) às $(agora)"; pacs P7110 0.02; for i in $(seq 1 12); do sleep 1; [ "$(imagens)" -ge 5 ] && break; done; sleep 2; echo "janelas: $(imagens)"; rato janelas | grep "camada 0" | head -3
for i in $(seq 1 40); do sleep 1; [ "$(registro 60s | grep -c 'transferência acabou')" -ge 2 ] && break; done; echo "chegaram às $(agora)"
teclar n; sleep 0.3; teclar x; sleep 1.5; teclar n; sleep 0.3; teclar x; sleep 2; foto depois-nx; echo "depois de N X: $(imagens)"
sete 125; sleep 0.5; foto seta; sete 36; for i in $(seq 1 14); do sleep 1; [ "$(imagens)" -ge 4 ] && break; done; sleep 2; foto proximo; diario 2m 16
