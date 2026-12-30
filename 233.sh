rato clique @790,700; sleep 0.5; teclar p; sleep 0.6; rato linha @700,850,701,851; sleep 0.7; foto d1
rato clique @760,850; sleep 0.8; foto d2
rato clique @850,850; sleep 0.3; rato clique @850,850; sleep 0.8; foto d3
/usr/bin/osascript -e 'tell application "System Events" to tell process "IsiX DICOM Viewer" to get name of every menu item of menu 1 of menu bar item "ROI" of menu bar 1'
