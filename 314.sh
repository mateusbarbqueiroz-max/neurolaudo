fechar; renovar
seta() { osascript -e "tell application \"System Events\" to key code $1 using command down"; }
axial() { rato clique "@$((X + 5 + (L - 12) * ($1 - 1) / 19)),$((Y + 39))"; sleep 1.5; }
abrir PL13261229 5; sleep 2
read X Y L A <<< "$(janela t2_tse_tra)"
rato clique "@$((X + L / 2)),$((Y + A - 100))"; sleep 1; axial 14
echo "--- axial na janela do STIR, e de volta"
read X Y L A <<< "$(janela t2_tirm_sag)"
rato clique "@$((X + L / 2)),$((Y + A - 60))"; sleep 1
rato clique @50,772; sleep 4; foto b1; rato clique @50,525; sleep 4; foto b2; diario 12s 20
echo "--- U no 14, ⌘→, U"
read X Y L A <<< "$(janela t2_tse_tra)"
rato clique "@$((X + L / 2)),$((Y + A - 100))"; sleep 1
teclar u "control down, option down"; sleep 8; foto b3; seta 124; sleep 8; foto b4; teclar u "control down, option down"; sleep 7; foto b5; diario 40s 20
echo "--- sagital do exame de março, à mão"
read X Y L A <<< "$(janela t2_tirm_sag)"
rato clique "@$((X + L / 2)),$((Y + A - 60))"; sleep 1
rato clique @50,1060; sleep 5; foto b6; diario 8s 20
