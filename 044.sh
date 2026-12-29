source "$RUNNER_TEMP/passos/compilar.sh"
frente; rato clique @1250,250; sleep 0.3; teclar l; sleep 0.2; rato linha @1213,340,1281,340 @1106,400,1387,400; sleep 0.3; teclar g; sleep 0.8; foto h1; echo "G: $(pbpaste)"
teclar n; sleep 0.3; teclar e; sleep 1; foto h2; for t in 2 1 1 0 1 2 2; do teclar $t; sleep 0.15; done; sleep 0.3; foto h3; rato tecla 36; sleep 0.8; foto h4; echo "E: $(pbpaste)"
teclar n; sleep 0.3; teclar a; sleep 1; foto h5; teclar e; teclar 1; teclar 4; teclar c; sleep 0.5; foto h6; rato tecla 36; sleep 0.8; foto h7; echo "A: $(pbpaste)"
teclar f; sleep 0.8; foto h8; echo "F: $(pbpaste)"; registro 2m | tail -6
