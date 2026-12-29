abrir PL03261229 6; rato clique @344,250; sleep 0.6; teclar l; sleep 0.5; printf "" | pbcopy
rato linha @220,360,400,360; sleep 0.6; teclar g; sleep 0.9; echo "1. um eixo: [$(pbpaste)]"
rato linha @310,300,310,420; sleep 0.6; teclar g; sleep 0.9; echo "2. com o outro eixo: [$(pbpaste)]"; foto b1
teclar f; sleep 0.9; echo "   texto: [$(pbpaste)]"
sete 51; sleep 0.5; rato clique @370,360; sleep 0.5; sete 51; sleep 0.6; foto b2
rato linha @225,362,390,362; sleep 0.6; rato linha @312,310,312,415; sleep 0.6; teclar g; sleep 0.9; echo "3. apagada e refeita: [$(pbpaste)]"; foto b3
teclar f; sleep 0.9; echo "   texto: [$(pbpaste)]"
/usr/bin/osascript -e 'tell application "System Events" to tell process "IsiX DICOM Viewer" to get name of every menu item of menu 1 of menu item "Seleção" of menu 1 of menu bar item "ROI" of menu bar 1'
