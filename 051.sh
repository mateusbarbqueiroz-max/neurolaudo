source "$RUNNER_TEMP/passos/compilar.sh"; renovar
abrir PL01261229 3; sleep 1; rato clique @1100,250; sleep 0.2; for i in $(seq 1 31); do rato tecla 124; done; meio 345 300 18; teclar l; sleep 0.2
rato linha @457,394,515,394 @486,372,486,416; sleep 0.2; rato clique @1100,250; sleep 0.3; rato linha @1379,335,1379,395; sleep 0.3; teclar g; sleep 0.8; foto p1; echo "G: $(pbpaste)"
teclar n; sleep 0.2; teclar h; sleep 0.8; foto p2; echo "H: $(pbpaste)"
teclar n; sleep 0.2; teclar x; sleep 1.5; foto p3; echo "X: $(pbpaste)"
abrir PL02261229 3; sleep 1; meio 200 300 55; teclar l; sleep 0.2; rato linha @334,358,342,358; for i in $(seq 1 30); do rato tecla 124; done; sleep 0.3; rato linha @330,358,346,358; sleep 0.3; teclar n; sleep 0.2; teclar s; sleep 0.8; foto p4; echo "S: $(pbpaste)"; registro 2m | tail -6
