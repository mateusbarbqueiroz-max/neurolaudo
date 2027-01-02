CO="control down, option down"
laudo() { osascript -e 'tell application "System Events" to tell process "TextEdit"' -e 'set frontmost to true' -e 'perform action "AXRaise" of window "laudo.txt"' -e 'end tell' >/dev/null; sleep 1.5; }
olhe() { echo "   $1: $(rato avista TextEdit laudo | cut -c1-60); foco: $(foco)"; }
ativa() { osascript -e 'tell application "System Events" to tell process "IsiX DICOM Viewer" to get name of (value of attribute "AXFocusedWindow")' 2>&1; }
serie() { for i in 1 2 3 4 5 6 7 8 9 10; do echo "      $((i * 4)) décimos: $(rato avista TextEdit laudo | cut -c1-40) ativa: $(ativa)"; sleep 0.1; done; }
abrir PL03261229 6; sleep 8; lugares
for p in 3200,500 2400,500 4000,500 3200,1100 3200,500; do
  laudo; olhe "antes"; rato clique @$p; serie; olhe "clique em $p"
done
registro 2m | tail -5
