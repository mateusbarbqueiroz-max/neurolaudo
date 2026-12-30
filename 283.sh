par() { # par CORTE: leva o T2 axial a este corte, chama o anterior, espera o nível, fotografa e volta
  read X Y L A <<< "$(rato janelas | awk -F ' [|] ' 'index($1, "t2_tse_tra") == 1 && $2 == "camada 0" { gsub(/[,x]/, " ", $3); print $3; exit }')"
  rato clique "@$((X + L / 2)),$((Y + A - 100))"; sleep 1
  rato clique "@$((X + 5 + (L - 12) * ($1 - 1) / 19)),$((Y + 39))"; sleep 1.5
  a=$(linhas); t=$(segundo); teclar u "control down, option down"; echo "$1: $(depois $t $a "comparação: mesmo nível|comparação: nível" 40)"; sleep 1.5; foto "par-$1"
  a=$(linhas); t=$(segundo); teclar u "control down, option down"; sleep 5
}
uptime
for c in 2 10 19; do par $c; done
uptime
diario 2m 14
