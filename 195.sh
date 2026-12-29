W="$(rato janelas | head -1)"; echo "$W"; X=$(echo "$W" | sed 's/.*| \([0-9]*\),.*/\1/'); Y=$(echo "$W" | sed 's/.*| [0-9]*,\([0-9]*\) .*/\1/')
voltar() { rato clique @$((X + 263)),$((Y + 27)); sleep 1.5; }
rato janelas | head -1; voltar; foto a; rato clique @810,612; sleep 2; foto locais; voltar; sleep 0.5; rato clique @971,512; sleep 2; foto telas
