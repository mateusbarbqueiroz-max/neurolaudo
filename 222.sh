rato clique @25,90; sleep 0.4; rato duplo @960,1000; sleep 1.8
rato linha @480,190,590,215; sleep 1.5; foto m-girado
rato duplo @1441,1000; sleep 1.8; printf "" | pbcopy
teclar a; sleep 0.5; rato clique @880,480; sleep 0.5; rato clique @960,600; sleep 0.5; rato clique @1040,480; sleep 0.7
teclar g "control down, option down"; sleep 1.0; foto m-angulo; echo "inclinado: [$(pbpaste)]"
/usr/bin/osascript -e 'tell application "System Events" to tell process "IsiX DICOM Viewer" to get name of every menu item of menu 1 of menu bar item "Janela" of menu bar 1' | tr ',' '\n' | grep "t1_\|MPR"
menu "Janela|Window" "t1_mprage_sag_p2_iso (7)"; sleep 1.2; rato janelas | grep "camada 0" | head -3; printf "" | pbcopy
teclar l; sleep 0.5; rato linha @700,760,860,760; sleep 0.7; teclar g; sleep 1; foto m-2d; echo "série na frente do MPR: [$(pbpaste)]"; diario 50s 4
