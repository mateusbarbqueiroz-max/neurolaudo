source "$RUNNER_TEMP/passos/compilar.sh"; frente
espera() { local a=0 b=-1 i; for i in $(seq 1 ${2:-8}); do sleep 0.7; a=$(imagens); [ "$a" -gt 1 ] && [ "$a" = "$b" ] && break; b=$a; done; echo "$1: $(imagens) janelas em $i voltas"; }
foco() { /usr/bin/osascript -e 'tell application "System Events" to tell process "IsiX DICOM Viewer" to get {role, description} of (value of attribute "AXFocusedUIElement")' 2>&1; }
foco; rato tecla 125; sleep 0.8; foto k1; foco; rato tecla 36; espera "depois de concluir, seta e Enter"; foto k2
