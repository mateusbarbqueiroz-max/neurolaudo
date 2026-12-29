fechar; abrir PL10261229C 4; rato janelas | grep "camada 0" | grep -v " | camada 0 | 0," | head; pacs P7104 0.02; echo "novo exame no PACS às $(agora)"
rato clique @400,500; sleep 0.3; teclar u; for i in $(seq 1 20); do sleep 1; anotado 20s "mesmo nível\|comparação: \|anterior" && break; done; sleep 3; foto lombar-u; echo "janelas com o anterior: $(imagens)"
sleep 30; echo "janelas depois da chegada: $(imagens) às $(agora)"; foto lombar-depois; diario 2m 14; grep -c "C-MOVE" "$RUNNER_TEMP/pacs.txt"
