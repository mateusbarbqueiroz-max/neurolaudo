fechar; abrir PL13261229 5; sleep 2
read X Y L A <<< "$(janela t2_tse_tra)"
rato clique "@$((X + L / 2)),$((Y + A - 100))"; sleep 1
rato clique "@$((X + 5 + (L - 12) * 13 / 19)),$((Y + 39))"; sleep 1.5; foto x0
read X Y L A <<< "$(janela t2_tirm_sag)"
rato clique "@$((X + L / 2)),$((Y + A - 60))"; sleep 1
rato clique @50,772; sleep 4; foto x1
rato clique @50,525; sleep 4; foto x2
rato clique @50,405; sleep 4; foto x3
diario 40s 40
