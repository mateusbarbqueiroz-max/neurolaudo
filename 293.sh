fechar; abrir PL04261229 5; sleep 2
read X Y L A <<< "$(janela t2_tse_tra)"; echo "PL04 T2 axial: $X $Y $L $A"
rato clique "@$((X + L / 2)),$((Y + A - 100))"; sleep 1
rato clique "@$((X + 5 + (L - 12) * 13 / 19)),$((Y + 39))"; sleep 1.5; foto d1
rato clique @50,772; sleep 4; foto d2
fechar; abrir PL13261229 5; sleep 2
read X Y L A <<< "$(janela t1_tse_tra)"
rato clique "@$((X + L / 2)),$((Y + A - 100))"; sleep 1
osascript -e 'tell application "System Events" to keystroke "w" using command down'; sleep 3
read X Y L A <<< "$(janela t2_tse_tra)"; echo "PL13 T2 axial: $X $Y $L $A"
rato clique "@$((X + L / 2)),$((Y + A - 100))"; sleep 1
rato clique "@$((X + 5 + (L - 12) * 13 / 19)),$((Y + 39))"; sleep 1.5; foto d3
rato clique @50,772; sleep 4; foto d4
rato janelas | head -9
