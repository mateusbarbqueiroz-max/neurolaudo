rato clique @638,427; sleep 1; echo "janela do resultado fechada: $(rato janelas | grep -c Volumetria)"
teclar n; sleep 0.3; teclar x; sleep 3; [ "$(imagens)" -gt 0 ] && { teclar n; sleep 0.3; teclar x; sleep 3; }
abrir RMT1 0; rato clique @900,600; sleep 0.6; teclar n; sleep 0.3; teclar v; sleep 3; teclar n; sleep 0.3; teclar x; sleep 3; [ "$(imagens)" -gt 0 ] && { teclar n; sleep 0.3; teclar x; sleep 3; }
echo "janelas depois de concluir: $(imagens)"
for i in $(seq 1 90); do rato janelas | grep -q "Volumetria cerebral" && break; sleep 2; done; echo "terminou às $(agora)"; sleep 20
echo "janelas 20 s depois do resultado: $(imagens)"; foto volta; rato janelas | head -4; diario 5m 9
