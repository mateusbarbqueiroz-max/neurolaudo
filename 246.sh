open -a "$APP" "$RUNNER_TEMP/fantoma"; sleep 4; rato clique @512,378; for i in $(seq 1 25); do sleep 1; [ "$(imagens)" -ge 1 ] && break; done; sleep 4; rato janelas | head -6; foto q0
rato clique 0.53,0.53; for i in $(seq 1 32); do rato tecla 124; done; sleep 1; teclar e; sleep 0.6
rato linha 0.50,0.60,0.51,0.61 0.60,0.60,0.61,0.61; sleep 0.8; printf "" | pbcopy; teclar g; sleep 1.2; foto q1; echo "1. area: [$(pbpaste)]"
menu "ROI" "Excluir todos os ROIs desta série|Delete All ROIs in this Series"; sleep 0.6; foto q2
