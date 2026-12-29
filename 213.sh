printf "" | pbcopy; abrir PL03261229 6
rato clique @344,250; sleep 0.6; teclar a; sleep 0.6
rato clique @290,280; sleep 0.4; rato clique @340,360; sleep 0.4; rato clique @390,280; sleep 0.8
teclar g; sleep 0.9; foto d-g; echo "copiado no axial: [$(pbpaste)]"
rato clique @790,800; sleep 0.8; menu "Visualizador 3D|3D Viewer" "MPR 3D|3D MPR"; sleep 12
teclar a; sleep 0.6; rato clique @1380,480; sleep 0.5; rato clique @1441,560; sleep 0.5; rato clique @1502,480; sleep 0.8; foto d-mpr1
printf "" | pbcopy; teclar g "control down, option down"; sleep 1.2; foto d-mpr2; echo "copiado no MPR: [$(pbpaste)]"; diario 1m 6
