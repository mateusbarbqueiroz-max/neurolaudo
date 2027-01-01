B=$(rato telas | sed -n 's/^tela [0-9]*: \([0-9]*\),0 1512x982.*/\1/p' | head -1); B=${B:-0}; echo "borda $B"
fechar; abrir PL13261229 3; sleep 4; rato clique "$(na_imagem t2_tse_sag 30 64)"; sleep 1
menu "Visualizador 3D" "MPR 3D"; sleep 10
sete 15 "control down, option down"; sleep 2
for p in 410,440 391,405 375,363 369,322 372,279; do rato clique "@$((B + ${p%,*})),${p#*,}"; sleep 1; done; foto mprMarcando; rato tecla 36; sleep 2; foto mprMarcado; diario 1m 4
osascript -e 'tell application "System Events" to keystroke "w" using command down'; sleep 3; fechar; sleep 1
abrir PL03261229 6; sleep 5; rato clique "$(na_imagem t2_tse_tra 64 64)"; for i in $(seq 1 18); do rato tecla 124; done; sleep 1
teclar l; sleep 1
p() { local q; q="$(na_imagem t2_tse_tra $1 $2)"; echo "${q#@}"; }
rato linha "@$(p 32 64),$(p 96 64)" "@$(p 64 40),$(p 64 88)"; sleep 1; printf "" | pbcopy; sete 5 "control down, option down"; sleep 2; foto medida; echo "copiado: $(pbpaste)"; diario 1m 4
