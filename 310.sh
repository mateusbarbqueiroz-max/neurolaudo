# clicar de novo na miniatura da série que a janela já mostra
fechar; abrir PL13261229 5; sleep 2
read X Y L A <<< "$(janela t2_tse_tra)"
rato clique "@$((X + L / 2)),$((Y + A - 100))"; sleep 1
rato clique "@$((X + 5 + (L - 12) * 13 / 19)),$((Y + 39))"; sleep 1.5; foto m0
rato clique @50,655; sleep 4; foto m1
rato clique @50,655; sleep 4; foto m2
diario 20s 20
