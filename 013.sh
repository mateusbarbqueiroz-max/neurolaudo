sub() { /usr/bin/osascript -e "tell application \"System Events\" to tell process \"IsiX DICOM Viewer\" to click menu item \"$3\" of menu 1 of menu item \"$2\" of menu 1 of menu bar item \"$1\" of menu bar 1" 2>&1; }
estado() { /usr/bin/osascript -e "tell application \"System Events\" to tell process \"IsiX DICOM Viewer\" to get value of attribute \"AXMenuItemMarkChar\" of menu item \"$3\" of menu 1 of menu item \"$2\" of menu 1 of menu bar item \"$1\" of menu bar 1" 2>&1; }
frente; rato clique @1694,850; rato tecla 124
sub "Visualizador 2D" "Sincronizar e propagar" "Sincronizar séries (estudos diferentes) na posição atual"; sleep 1
estado "Visualizador 2D" "Sincronizar e propagar" "Sincronizar séries (estudos diferentes) na posição atual"
estado "Visualizador 2D" "Sincronizar e propagar" "Sincronizar séries (mesmo estudo)"
for i in $(seq 3); do rato tecla 124; done; sleep 1; foto 1
rato clique @1694,400; for i in $(seq 5); do rato tecla 123; done; sleep 1; foto 2
/usr/bin/osascript -e 'tell application "System Events" to tell process "IsiX DICOM Viewer" to get name of every menu item of menu 1 of menu item "Sincronizar e propagar" of menu 1 of menu bar item "Visualizador 2D" of menu bar 1'
