source "$RUNNER_TEMP/passos/compilar.sh"; frente; fechar
diario() { log show --last ${1:-1m} --style compact --predicate 'subsystem == "app.neurolaudo.isixplugin"' 2>/dev/null | cut -c12-24,81-230 | tail -${2:-8}; }
espera() { local a=0 b=-1 i; for i in $(seq 1 14); do sleep 0.7; a=$(imagens); [ "$a" -gt 1 ] && [ "$a" = "$b" ] && break; b=$a; done; echo "$1: $(imagens) janelas em $i voltas"; }
menu "Arquivo|File" "Mostrar janela do banco de dados|Show Database Window"; sleep 1.5; foto j0
rato clique @300,300; sleep 0.6; foto j1; rato tecla 36; espera "Enter na lista"; foto j2
frente; teclar n; sleep 0.3; teclar x; sleep 1.5; foto j3; teclar n; sleep 0.3; teclar x; sleep 2; foto j4
/usr/bin/osascript -e 'tell application "System Events" to get name of first process whose frontmost is true'
diario 1m 8
