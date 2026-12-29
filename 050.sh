source "$RUNNER_TEMP/passos/compilar.sh"; renovar
abrir PL03261229 5; sleep 1.5; meio 345 400; teclar u; sleep 3.6; foto o1
teclar l; sleep 0.2; rato linha @344,662,460,662 @402,617,402,707; sleep 0.2; rato clique @1500,300; sleep 0.3
rato linha @1244,662,1360,662 @1302,617,1302,707; sleep 0.3; teclar g; sleep 0.8; foto o2; echo "G: $(pbpaste)"
teclar f; sleep 0.8; echo "F: $(pbpaste)"; foto o3
/usr/bin/osascript -e 'tell application "System Events" to key code 124 using {command down}'; sleep 3; foto o4
teclar n; sleep 0.2; teclar n; sleep 0.8; foto o5; teclar u; sleep 3; foto o6; registro 2m | grep -v tecla | tail -5
