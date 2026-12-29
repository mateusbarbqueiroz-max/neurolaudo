source "$RUNNER_TEMP/passos/compilar.sh"; frente
diario() { log show --last ${1:-1m} --style compact --predicate 'subsystem == "app.neurolaudo.isixplugin"' 2>/dev/null | cut -c12-24,81-230 | tail -${2:-8}; }
printf nada | pbcopy
rato clique @205,89; sleep 0.4; rato linha @1323,591,1354,591 @1338,577,1338,606; sleep 0.5; foto m2
rato linha @413,860,443,860; sleep 0.5; foto m3
teclar g "control down, option down"; sleep 1.5; foto m4; echo "MPR, G: $(pbpaste)"
rato clique @16,47; sleep 1.5; foto m5
frente; rato clique @345,200; sleep 0.3; meio 345 324 18
/usr/bin/osascript -e 'tell application "System Events" to key down option'; rato rolar 345,324,1,3; sleep 0.3
/usr/bin/osascript -e 'tell application "System Events" to key up option'; sleep 0.8; foto m6
diario 1m 5
