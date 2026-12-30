rato resolucao 1920x1080; sleep 2
abrir PL13261229 5; sleep 2
par() { # par CORTE: leva o T2 axial a este corte, chama o anterior, fotografa e volta
  read X Y L A <<< "$(rato janelas | awk -F ' [|] ' 'index($1, "t2_tse_tra") == 1 && $2 == "camada 0" { gsub(/[,x]/, " ", $3); print $3; exit }')"
  rato clique "@$((X + L / 2)),$((Y + A - 100))"; sleep 0.8
  rato clique "@$((X + 5 + (L - 12) * ($1 - 1) / 19)),$((Y + 39))"; sleep 1
  teclar u "control down, option down"; sleep 6; foto "par-$1"
  teclar u "control down, option down"; sleep 5
}
for c in 2 10 19; do par $c; done
diario 2m 12
