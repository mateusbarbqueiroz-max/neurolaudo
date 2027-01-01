telas() { osascript "$RUNNER_TEMP/telas.scpt.txt" | grep -v '^    \[missing\|^ *$'; }
frente; sleep 1
# Arrasta a janela para cima pela barra de título, como quem não vê o fim dela.
osascript -e 'tell application "System Events" to tell process "IsiX DICOM Viewer" to set position of window "Receptor DICOM" to {683, 31}'; sleep 1
foto receptor; rato janelas | grep Receptor
