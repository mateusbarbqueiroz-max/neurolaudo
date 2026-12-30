rato tecla 124; sleep 1; foto b1
teclar u "control down, option down"; sleep 5; foto b2
read X Y L A <<< "$(rato janelas | awk -F ' [|] ' 'index($1, "t2_tse_tra") == 1 && $2 == "camada 0" { gsub(/[,x]/, " ", $3); print $3; exit }')"
echo "T2 axial: $X $Y $L $A"
rato clique "@$((X + L / 2)),$((Y + A - 100))"; sleep 1
rato clique "@$((X + 5 + (L - 12) * 13 / 19)),$((Y + 39))"; sleep 1.5; foto b3
rato janelas | head -12
