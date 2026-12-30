printf "" | pbcopy
rato duplo @150,540; sleep 1.5; foto k1
teclar l; sleep 0.6; rato linha @900,760,1000,768; sleep 0.8; foto k2
teclar p; sleep 0.6; rato clique @950,800; sleep 0.8; foto k3
teclar g "control down, option down"; sleep 1.2; echo "1. MPR, linha e ponto: [$(pbpaste)]"; foto k4
