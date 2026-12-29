sete 51; sleep 0.6; sete 49; sleep 0.6; foto e-eixos
teclar a; sleep 0.4; rato clique @1380,480; sleep 0.5; rato clique @1441,560; sleep 0.5; rato clique @1502,480; sleep 0.8; foto e-mpr1
printf "" | pbcopy; teclar g "control down, option down"; sleep 1.0; foto e-mpr2; echo "copiado no MPR: [$(pbpaste)]"
printf "" | pbcopy; teclar g "control down, option down"; sleep 1.0; echo "de novo: [$(pbpaste)]"; diario 40s 5
/usr/bin/osascript -e 'tell application "System Events" to tell process "IsiX DICOM Viewer" to get name of every menu item of menu 1 of menu bar item "ROI" of menu bar 1' | tr ',' '\n' | head -60
