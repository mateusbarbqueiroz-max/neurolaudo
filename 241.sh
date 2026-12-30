teclar w; rato duplo 0.078,0.5; sleep 1.2; foto m0
rato duplo 0.87,0.93; sleep 1.5; teclar a; sleep 0.6; for p in 0.458,0.43 0.5,0.54 0.542,0.43; do rato clique $p; sleep 0.5; done
printf "" | pbcopy; teclar g "control down, option down"; sleep 1.2; echo "1. angulo: [$(pbpaste)]"; foto m1
teclar w; sleep 0.3; rato duplo 0.87,0.93; sleep 1.2; foto m2
rato duplo 0.078,0.5; sleep 1.5; teclar l; sleep 0.5; rato linha 0.47,0.704,0.53,0.711; sleep 0.7; teclar p; sleep 0.5; rato clique 0.5,0.74; sleep 0.7
printf "" | pbcopy; teclar g "control down, option down"; sleep 1.2; echo "2. tonsilas: [$(pbpaste)]"; foto m3
