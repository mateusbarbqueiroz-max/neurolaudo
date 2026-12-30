fechar; abrir PL13261229 5; sleep 2
read X Y L A <<< "$(janela t2_tse_tra)"
rato clique "@$((X + L / 2)),$((Y + A - 100))"; sleep 1
rato clique "@$((X + 5 + (L - 12) * 13 / 19)),$((Y + 39))"; sleep 1.5
teclar u "control down, option down"; sleep 8; foto u1
osascript -e 'tell application "System Events" to key code 124 using command down'; sleep 7; foto u2
teclar u "control down, option down"; sleep 6; foto u3
rato janelas | head -14
diario 1m 40
