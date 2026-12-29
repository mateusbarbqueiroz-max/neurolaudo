frente; menu "Janela|Window" "Banco de dados|Database|Janela do banco de dados|Mostrar janela do banco de dados"; sleep 2; janelas | head -14 | cut -c1-900; foto 1
/usr/bin/osascript -e 'tell application "System Events" to tell process "IsiX DICOM Viewer" to get name of every menu item of menu 1 of menu bar item "Janela" of menu bar 1'
