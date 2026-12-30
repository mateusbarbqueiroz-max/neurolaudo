fechar; renovar
seta() { osascript -e "tell application \"System Events\" to key code $1 using command down"; }
abrir PL13261229 5; sleep 2
read X Y L A <<< "$(janela t2_tse_tra)"
rato clique "@$((X + L / 2)),$((Y + A - 100))"; sleep 1
rato clique "@$((X + 5 + (L - 12) * 13 / 19)),$((Y + 39))"; sleep 1.5
seta 124; sleep 7; seta 123; sleep 7; foto w2; diario 20s 40 | grep -v DIAG
echo "--- exame grande"
fechar; abrir PL12261229 7; sleep 4; foto g1; diario 1m 40
seta 124; sleep 15; foto g2; seta 123; sleep 15; foto g3; diario 35s 60
