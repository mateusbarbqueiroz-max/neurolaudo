source "$RUNNER_TEMP/passos/compilar.sh"; frente; sleep 0.5
abrir PL06261229 4; sleep 1; menu "Janela" "Banco de dados" >/dev/null 2>&1; teclar d "command down"; sleep 1; foto r0
rato janelas | grep -i "banco" | head -3
rato duplo @700,391; sleep 7; foto r1; rato janelas | grep "camada 0" | wc -l
teclar j; sleep 3.5; foto r2
teclar "?" ; sleep 0.3; menu "Plug-ins" "Outros" "NeuroLaudo: ajuda"; sleep 1.5; foto r3; rato tecla 53; sleep 0.5; foto r4
registro 1m | tail -6
