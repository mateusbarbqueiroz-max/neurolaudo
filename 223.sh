fechar; abrir PL03261229 6; rato clique @790,800; sleep 0.8; menu "Visualizador 3D|3D Viewer" "MPR 3D|3D MPR"; sleep 11
teclar l; sleep 1; rato linha 0.70,0.45,0.70,0.58 0.68,0.68,0.85,0.68 0.15,0.71,0.15,0.81; sleep 1; printf "" | pbcopy
medidas "Volume de hematoma (A x B x C x 0,52)"; sleep 1.5; echo "hematoma: [$(pbpaste)]"
teclar w; rato duplo 0.87,0.93; sleep 2; teclar a; sleep 1
for p in 0.458,0.43 0.5,0.54 0.542,0.43; do rato clique $p || true; sleep 1; done
printf "" | pbcopy; teclar g "control down, option down"; sleep 2; foto n-angulo; echo "ângulo: [$(pbpaste)]"
printf "" | pbcopy; medidas "Corpo caloso (índice ou ângulo)"; sleep 1.5; echo "pelo menu: [$(pbpaste)]"
