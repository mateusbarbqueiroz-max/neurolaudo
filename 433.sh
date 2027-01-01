telas() { osascript "$RUNNER_TEMP/telas.scpt.txt" | grep -v '^    \[missing\|^ *$'; }
frente; sleep 1; teclar h "command down, shift down"; sleep 3; foto inicio1
rato janelas | grep -i isix | cut -c1-140 | head
osascript -e 'tell application "System Events" to tell (first process whose frontmost is true) to get name of every button of window 1' 2>&1 | cut -c1-400
teclar n "command down, shift down"; sleep 3; foto nova; telas | head -30
