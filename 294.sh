fechar; renovar
abrir PL13261229 5; sleep 2
read X Y L A <<< "$(janela t2_tse_tra)"
rato clique "@$((X + L / 2)),$((Y + A - 100))"; sleep 1
rato clique "@$((X + 5 + (L - 12) * 2 / 19)),$((Y + 39))"; sleep 2; foto e1
date +%T; rato clique @50,772; sleep 5; foto e2
diario 12s 60
