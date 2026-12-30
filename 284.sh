niveis() { diario 10m 400 | grep -c "comparação: mesmo nível\|comparação: nível" || true; }
par() { # par CORTE: leva o T2 axial a este corte, chama o anterior, espera o nível, fotografa e volta
  read X Y L A <<< "$(rato janelas | awk -F ' [|] ' 'index($1, "t2_tse_tra") == 1 && $2 == "camada 0" { gsub(/[,x]/, " ", $3); print $3; exit }')"
  rato clique "@$((X + L / 2)),$((Y + A - 100))"; sleep 1
  rato clique "@$((X + 5 + (L - 12) * ($1 - 1) / 19)),$((Y + 39))"; sleep 1.5
  antes=$(niveis); teclar u "control down, option down"
  for i in $(seq 1 25); do [ "$(niveis)" -gt "$antes" ] && break; sleep 0.6; done
  sleep 1.2; foto "par-$1"; teclar u "control down, option down"; sleep 4
}
uptime
for c in 2 10 19; do par $c; done
diario 2m 14
