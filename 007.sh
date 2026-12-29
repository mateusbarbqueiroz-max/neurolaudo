frente; rato duplo 300 233; sleep 4; foto 1
filtros "x" >/dev/null 2>&1; menu "Plug-ins" "x" 2>&1 | tail -1
registro 1m | tail -3
exames "Protocolo de neuro (RM ou TC)"; sleep 6; foto 2; registro 1m | tail -5
/usr/bin/osascript -e 'tell application "System Events" to tell process "IsiX DICOM Viewer" to get {name, position, size} of every window'
