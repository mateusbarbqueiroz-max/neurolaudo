CO="control down, option down"; L="$(basename "$BANCO")"
laudo() { osascript -e 'tell application "System Events" to tell process "TextEdit"' -e 'set frontmost to true' -e 'perform action "AXRaise" of window "laudo.txt"' -e 'end tell' >/dev/null; sleep 1.5; }
olhe() { echo "   $1: laudo $(rato avista TextEdit laudo | cut -c1-5); lista $(rato avista "IsiX DICOM Viewer" "$L" | cut -c1-5); foco: $(foco); $(imagens) imagens"; }
anota() { log show --last 4m --style compact --predicate 'subsystem == "app.neurolaudo.isixplugin"' 2>/dev/null | grep -v "^Timestamp" | sed 's/^[0-9-]* //; s/ *[A-Za-z]* *IsiX[^]]*\] / /; s/.app.neurolaudo.isixplugin:plugin. //' | cut -c1-200 > registro.txt; }

frente; rato janelas | grep -q "^$L" || { menu "Arquivo" "Mostrar janela do banco de dados"; menu "Janela" "Banco de dados"; sleep 2; }
abrir PL03261229 6; sleep 8; laudo; rato clique @2950,1100; sleep 2; olhe "MPR: antes"
menu "Visualizador 3D" "MPR 3D"; sleep 14; rato janelas | grep "camada 0" | head -4 | cut -c1-90
olhe "H. MPR aberto"; laudo; rato clique @3200,500; sleep 2.5; olhe "H. laudo e clique no MPR"; fotos l3-mpr
sete 13 "command down"; sleep 2; olhe "H. MPR fechado (⌘W)"
for i in 1 2 3 4 5 6 7; do n="$(imagens)"; [ "$n" = 0 ] && break; sete 13 "command down"; for j in 1 2 3 4 5 6; do [ "$(imagens)" != "$n" ] && break; sleep 0.4; done; done; sleep 1.5
olhe "E. imagens fechadas uma a uma (⌘W)"; fotos l3-fechadas
anota
