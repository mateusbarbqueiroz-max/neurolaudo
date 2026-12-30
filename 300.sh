fechar; renovar
abrir PL13261229 5; sleep 2
esquerda() { rato janelas | awk -F ' [|] ' '$2 == "camada 0" && index($1, "_tra") { gsub(/[,x]/, " ", $3); print $3 }' | sort -n | head -1; }
read X Y L A <<< "$(esquerda)"
rato clique "@$((X + L / 2)),$((Y + A - 100))"; sleep 0.8
rato clique "@$((X + 5 + (L - 12) * 13 / 19)),$((Y + 39))"; sleep 1
rato clique @50,772; sleep 3; foto s14
diario 1m 60 | cut -c1-260
