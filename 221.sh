abrir PL03261229 6; rato clique @790,800; sleep 0.8; menu "Visualizador 3D|3D Viewer" "MPR 3D|3D MPR"; sleep 11
printf "" | pbcopy; teclar a; sleep 0.5; rato clique @1380,480; sleep 0.5; rato clique @1441,560; sleep 0.5; rato clique @1502,480; sleep 0.7
teclar g "control down, option down"; sleep 1.0; foto l-falta; echo "faltou um ponto: [$(pbpaste)]"
sete 51; sleep 0.5; rato clique @25,90; sleep 0.5; rato duplo @1441,900; sleep 2; foto l-ampliado
teclar a; sleep 0.5; rato clique @880,480; sleep 0.5; rato clique @960,600; sleep 0.5; rato clique @1040,480; sleep 0.7
teclar g "control down, option down"; sleep 1.0; foto l-angulo; echo "ampliado: [$(pbpaste)]"; diario 50s 5
