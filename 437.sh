rato clique @809,411; sleep 4; foto banco; rato janelas | grep -i isix | cut -c1-140 | head -5
J=$(rato janelas | grep -i "Banco de dados" | head -1); echo "$J"
osascript -e 'tell application "System Events" to tell process "IsiX DICOM Viewer" to set position of window "Banco de dados" to {300, 31}' 2>&1; sleep 1; foto banco2
