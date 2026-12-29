printf "" | pbcopy
rato clique @344,250; sleep 0.6; teclar a; sleep 0.6
rato clique @290,280; sleep 0.4; rato clique @340,360; sleep 0.4; rato clique @390,280; sleep 0.8; foto b-angulo
teclar g; sleep 1.6; foto b-g; echo "copiado: [$(pbpaste)]"; diario 1m 4
rato clique @790,800; sleep 0.8; menu "Visualizador 3D|3D Viewer" "MPR 3D|3D MPR"; sleep 14; rato janelas | grep "camada 0" | head -5; foto b-mpr
