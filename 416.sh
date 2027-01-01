tela2() { screencapture -x -t jpg "$1-0.jpg" "$1.jpg"; rm -f "$1-0.jpg"; }
osascript -e 'tell application "System Events" to set position of window 1 of process "TextEdit" to {200, 200}'
open -a TextEdit; sleep 2
echo "na frente: $(foco)"; rato rolar @2298,760,3,1; sleep 2; rato rolar @3050,560,3,1; sleep 2; tela2 atras; echo "na frente: $(foco)"
frente; sleep 2; rato rolar @2298,760,3,1; sleep 2; rato rolar @3050,560,3,1; sleep 2; tela2 frente2; echo "na frente: $(foco)"
