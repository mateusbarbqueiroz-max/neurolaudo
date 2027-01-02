CO="control down, option down"; L="$(basename "$BANCO")"
laudo() { osascript -e 'tell application "System Events" to tell process "TextEdit"' -e 'set frontmost to true' -e 'perform action "AXRaise" of window "laudo.txt"' -e 'end tell' >/dev/null; sleep 1.5; }
olhe() { echo "   $1: laudo $(rato avista TextEdit laudo | cut -c1-5); lista $(rato avista "IsiX DICOM Viewer" "$L" | cut -c1-5); foco: $(foco); $(imagens) imagens"; }
anota() { log show --last 4m --style compact --predicate 'subsystem == "app.neurolaudo.isixplugin"' 2>/dev/null | grep -v "^Timestamp" | sed 's/^[0-9-]* //; s/ *[A-Za-z]* *IsiX[^]]*\] / /; s/.app.neurolaudo.isixplugin:plugin. //' | cut -c1-200 > registro.txt; }

fechar; sleep 1; laudo; abrir PL03261229 6; sleep 9; olhe "exame aberto"; laudo; rato clique @2950,1100; sleep 2.5; olhe "MPR: antes"
menu "Visualizador 3D" "MPR 3D"; sleep 14; rato janelas | grep "camada 0" | head -4 | cut -c1-90
olhe "H. MPR aberto"; laudo; rato clique @3200,500; sleep 2.5; olhe "H. laudo e clique no MPR"; fotos l4-mpr
laudo; sete 5 "$CO"; sleep 2; olhe "H. G com o laudo na frente"
frente; sete 13 "command down"; sleep 2.5; olhe "H. MPR fechado (⌘W)"
anota
