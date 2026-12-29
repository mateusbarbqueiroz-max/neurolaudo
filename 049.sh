source "$RUNNER_TEMP/passos/compilar.sh"; renovar
abrir PL03261229 5; sleep 1.5; meio 345 400; teclar u; sleep 4; foto n1
teclar l; sleep 0.2; rato linha @344,662,460,662 @402,617,402,707; sleep 0.3; foto n2
rato linha @1244,662,1360,662 @1302,617,1302,707; sleep 0.3; teclar g; sleep 0.8; foto n3; echo "G: $(pbpaste)"
teclar f; sleep 0.5; echo "F: $(pbpaste)"
teclar n; sleep 0.3; teclar t; sleep 0.5; teclar j; sleep 0.6; teclar u; sleep 3; foto n4
teclar n; sleep 0.3; teclar x; sleep 1.5; foto n5; registro 2m | tail -12
