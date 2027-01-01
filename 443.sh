telas() { osascript "$RUNNER_TEMP/telas.scpt.txt" | grep -v '^    \[missing\|^ *$'; }
telas | head -30; foto agora; registro 6m | tail -40
