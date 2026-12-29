rato clique @400,575; sleep 1; foto sel-antes; pacs P7109 0.02
for i in $(seq 1 45); do sleep 1; [ "$(registro 50s | grep -c 'fica na lista')" -ge 2 ] && break; done; sleep 4; foto sel-depois; echo "janelas: $(imagens)"; diario 1m 6
