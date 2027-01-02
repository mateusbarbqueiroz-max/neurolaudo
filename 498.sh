ordem() { "$RUNNER_TEMP/ordem" "$@"; }
frente; fechar; sleep 1
ordem | grep -q "Preferências" || { sete 43 "command down"; sleep 3; }
ordem | grep "Preferências" | head -2
L=$(ordem | grep "Preferências" | head -1 | awk -F ' [|] ' '{ print $4 }'); X=${L%%,*}; Y=${L#*,}; Y=${Y%% *}
rato clique @$((X + 289)),$((Y + 196)); sleep 3; ordem | head -2; fotos d9-telas
