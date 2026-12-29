source "$RUNNER_TEMP/passos/compilar.sh"; frente
diario() { log show --last ${1:-1m} --style compact --predicate 'subsystem == "app.neurolaudo.isixplugin"' 2>/dev/null | cut -c12-24,81-230 | tail -${2:-8}; }
espera() { local a=0 b=-1 i; for i in $(seq 1 ${2:-10}); do sleep 0.7; a=$(imagens); [ "$a" -gt 1 ] && [ "$a" = "$b" ] && break; b=$a; done; echo "$1: $(imagens) janelas em $i voltas; $(rato janelas | grep 'camada 0' | sed -n 3p)"; }
foco() { /usr/bin/osascript -e 'tell application "System Events" to tell process "IsiX DICOM Viewer" to get {role, description} of (value of attribute "AXFocusedUIElement")' 2>&1; }
menu "Arquivo|File" "Mostrar janela do banco de dados|Show Database Window"; sleep 1.5
rato clique @300,382; sleep 0.6; rato tecla 36; espera "Enter na lista"
frente; teclar n; sleep 0.3; teclar x; sleep 1.2; foto w0; teclar n; sleep 0.3; teclar x; sleep 1.5; foco; foto w1
rato tecla 125; sleep 0.8; foto w2; rato tecla 36; espera "seta e Enter"; foto w3
frente; teclar n; sleep 0.3; teclar x; sleep 1.2; teclar n; sleep 0.3; teclar x; sleep 1.5; foto w4; rato tecla 125; sleep 0.6; rato tecla 36; espera "o seguinte"; foto w5
diario 1m 14
