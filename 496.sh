ordem() { "$RUNNER_TEMP/ordem" "$@"; }
laudo() { osascript -e 'tell application "System Events" to set frontmost of process "TextEdit" to true'; sleep 1.5; }
frente; sleep 1
osascript -e 'tell application "System Events" to tell process "IsiX DICOM Viewer" to get name of every menu item of menu 1 of menu bar item "Rede" of menu bar 1'
osascript -e 'tell application "System Events" to tell process "IsiX DICOM Viewer" to get name of every menu item of menu 1 of menu bar item "Janela" of menu bar 1'
echo "== busca no PACS aberta no monitor 1, depois o laudo, depois um clique na imagem"
rato clique @340,100; sleep 4; ordem | awk -F ' [|] ' '{ split($4, p, ","); if (p[1] + 0 < 1900) print "   " $0 }'
abrir PL03261229 6; sleep 3
laudo; echo "   antes: $(ordem avista TextEdit)"; rato clique @2300,900; sleep 1.5; echo "   depois: $(ordem avista TextEdit)"
ordem | awk -F ' [|] ' '{ split($4, p, ","); if (p[1] + 0 < 1900) print "   " $0 }'
echo "== Ajustes…"; sete 43 "command down"; sleep 4; ordem | head -5; fotos d7-ajustes
