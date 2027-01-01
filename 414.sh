tela2() { screencapture -x -t jpg "$1-0.jpg" "$1.jpg"; rm -f "$1-0.jpg"; }
open -a TextEdit; sleep 4; osascript -e 'tell application "TextEdit" to activate' ; osascript -e 'tell application "TextEdit" to make new document' >/dev/null 2>&1; sleep 2; echo "na frente: $(foco)"
rato rolar @2298,760 3; sleep 1; rato rolar @3050,560 3; sleep 2; tela2 atras; echo "na frente: $(foco)"
frente; sleep 2; rato rolar @2298,760 -3; sleep 2; tela2 frente2
