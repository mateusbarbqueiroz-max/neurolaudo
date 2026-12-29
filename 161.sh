busca_automatica 0; fechar; abrir PL01261229 3; rato clique @400,500; sleep 0.3; teclar u; for i in $(seq 1 15); do sleep 1; anotado 15s "mesmo nível" && break; done; sleep 2
echo "atual e anterior: $(imagens) janelas"; rato janelas | grep "camada 0" | head -4
rato clique @400,500; sleep 0.4; teclar n; sleep 0.3; teclar a; sleep 2; foto asp-1; rato janelas | head -4
teclar l; sleep 0.4; teclar i; sleep 0.8
rato clique @1500,600; sleep 1; foto asp-2
