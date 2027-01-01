telas() { osascript "$RUNNER_TEMP/telas.scpt.txt" 2>/dev/null | grep -v '^    \[missing\|^ *$'; }
ID=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/Info.plist")
v() { echo "$1: $(for k in AUTOCLEANINGDATE AUTOCLEANINGDATEOPENED AUTOCLEANINGDATEPRODUCED; do printf '%s ' "$(defaults read "$ID" $k 2>/dev/null || echo -)"; done)"; }
v antes; rato clique @614,772; sleep 2; v "condição desmarcada"; rato clique @337,750; sleep 2; v "caixa principal sem condição"; foto semCondicao; telas | head -8
rato clique @614,772; sleep 2; v "condição marcada depois"; foto comCondicao
