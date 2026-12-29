editor() { /usr/bin/osascript -e 'tell application "TextEdit" to get text of document 1' 2>&1; }
open -a TextEdit; sleep 1; echo "na frente: $(foco)"; pbcopy < /dev/null
sete 14 "control down, option down"; sleep 2; echo "⌃⌥E, na frente: $(foco)"; foto escalas
teclar 2; sleep 1; foto nota; sete 36; sleep 1.5; echo "Enter, na frente: $(foco); copiado: $(pbpaste)"
teclar "abc"; sleep 1; echo "no editor: $(editor)"
rato janelas | head -4; foto depois
diario 1m 5
