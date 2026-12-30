fechar; renovar
seta() { osascript -e "tell application \"System Events\" to key code $1 using command down"; }
abrir PL13261229 5; sleep 2
read X Y L A <<< "$(janela t2_tse_tra)"
rato clique "@$((X + L / 2)),$((Y + A - 100))"; sleep 1
rato clique "@$((X + 5 + (L - 12) * 13 / 19)),$((Y + 39))"; sleep 1.5
date +%T; seta 124; sleep 7; date +%T; seta 123; sleep 7; diario 20s 90
