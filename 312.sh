fechar; renovar
seta() { osascript -e "tell application \"System Events\" to key code $1 using command down"; }
axial() { rato clique "@$((X + 5 + (L - 12) * ($1 - 1) / 19)),$((Y + 39))"; sleep 1.5; }
abrir PL13261229 5; sleep 2
read X Y L A <<< "$(janela t2_tse_tra)"
rato clique "@$((X + L / 2)),$((Y + A - 100))"; sleep 1
echo "--- T2, T1, T2 na mesma janela, a partir do 14 e do 9"
axial 14; rato clique @50,772; sleep 3; rato clique @50,655; sleep 3; foto a1; axial 9; rato clique @50,772; sleep 3; foto a2; rato clique @50,655; sleep 3
diario 25s 20
echo "--- todas as janelas: ⌘→ e ⌘←"
axial 14; seta 124; sleep 7; seta 123; sleep 7; foto a3; diario 17s 20
echo "--- axial na janela do STIR, e de volta"
read X Y L A <<< "$(janela t2_tirm_sag)"
rato clique "@$((X + L / 2)),$((Y + A - 60))"; sleep 1
rato clique @50,772; sleep 4; foto a4; diario 10s 20
