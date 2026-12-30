fechar; renovar
abrir PL13261229 5; sleep 2
esquerda() { rato janelas | awk -F ' [|] ' '$2 == "camada 0" && index($1, "_tra") { gsub(/[,x]/, " ", $3); print $3 }' | sort -n | head -1; }
vez=0
for c in 14 6 9 13 16 18 20 2 1 11; do
  read X Y L A <<< "$(esquerda)"
  rato clique "@$((X + L / 2)),$((Y + A - 100))"; sleep 0.8
  rato clique "@$((X + 5 + (L - 12) * (c - 1) / 19)),$((Y + 39))"; sleep 1
  if [ $vez = 0 ]; then rato clique @50,772; vez=1; else rato clique @50,655; vez=0; fi
  sleep 3; echo "do $c: $(diario 5s 40 | grep 'série trocada' | tail -1 | cut -c14-)"; foto "s$c"
done
