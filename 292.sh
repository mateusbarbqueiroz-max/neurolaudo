rato clique @1157,167; sleep 1
fechar; abrir PL13261229 5; sleep 2
read X Y L A <<< "$(janela t2_tse_tra)"; echo "T2 axial: $X $Y $L $A"
rato clique "@$((X + L / 2)),$((Y + A - 100))"; sleep 1
rato clique "@$((X + 5 + (L - 12) * 13 / 19)),$((Y + 39))"; sleep 1.5; foto c1
rato clique @50,772; sleep 4; foto c2
rato clique @50,655; sleep 4; foto c3
diario 1m 6
