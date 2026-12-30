/usr/bin/osascript -e 'tell application "System Events" to tell process "IsiX DICOM Viewer" to get name of every menu item of menu 1 of menu bar item "ROI" of menu bar 1' | tr ',' '\n' | grep -i "exclu\|apag\|remov\|delet"
/usr/bin/osascript -e 'tell application "System Events" to tell process "IsiX DICOM Viewer" to get name of every menu of menu bar 1' | cut -c1-300
fechar; abrir PL03261229 6; rato clique @640,1000; sleep 0.6; menu "ROI" "Seleção" "Selecionar todos os ROIs desta série"; sleep 0.6; sete 51; sleep 0.8; foto f1
