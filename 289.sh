niveis() { diario 10m 400 | grep -c "comparação: mesmo nível\|comparação: nível" || true; }
abrir PL13261229 5; sleep 2
read X Y L A <<< "$(rato janelas | awk -F ' [|] ' 'index($1, "t2_tse_tra") == 1 && $2 == "camada 0" { gsub(/[,x]/, " ", $3); print $3; exit }')"
rato clique "@$((X + L / 2)),$((Y + A - 100))"; sleep 1
rato clique "@$((X + 5)),$((Y + 39))"; sleep 1.5
antes=$(niveis); teclar u "control down, option down"
for i in $(seq 1 40); do [ "$(niveis)" -gt "$antes" ] && break; sleep 0.6; done
sleep 1.5
for k in $(seq 1 20); do foto "s$(printf %02d $k)"; rato tecla 124; sleep 0.7; done
uptime
