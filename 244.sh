fechar; rato resolucao 1024x768; sleep 1.5
[ -d "$RUNNER_TEMP/fantoma" ] || python3 "$RAIZ/engine/scripts/make_phantom.py" "$RUNNER_TEMP/fantoma" | tail -1
open -a "$APP" "$RUNNER_TEMP/fantoma"; for i in $(seq 1 30); do sleep 1; [ "$(imagens)" -ge 1 ] && break; done; sleep 3; rato janelas | head -6; foto p0
rato clique 0.53,0.53; for i in $(seq 1 32); do rato tecla 124; done; sleep 1; teclar e; sleep 0.6
rato linha 0.50,0.60,0.51,0.61 0.60,0.60,0.61,0.61; sleep 0.8; printf "" | pbcopy; teclar g; sleep 1.2; foto p1; echo "1. area: [$(pbpaste)]"
menu "ROI" "Excluir todos os ROIs desta série|Delete All ROIs in this Series"
