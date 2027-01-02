CO="control down, option down"; L="$(basename "$BANCO")"
laudo() { osascript -e 'tell application "System Events" to tell process "TextEdit"' -e 'set frontmost to true' -e 'perform action "AXRaise" of window "laudo.txt"' -e 'end tell' >/dev/null; sleep 1.5; }
olhe() { echo "   $1: laudo $(rato avista TextEdit laudo | cut -c1-5); lista $(rato avista "IsiX DICOM Viewer" "$L" | cut -c1-5); foco: $(foco); $(imagens) imagens"; }
anota() { log show --last 4m --style compact --predicate 'subsystem == "app.neurolaudo.isixplugin"' 2>/dev/null | grep -v "^Timestamp" | sed 's/^[0-9-]* //; s/ *[A-Za-z]* *IsiX[^]]*\] / /; s/.app.neurolaudo.isixplugin:plugin. //' | cut -c1-200 > registro.txt; }

abrir PL03261229 6; sleep 8; laudo; rato clique @3200,500; sleep 2; olhe "E. antes"
for i in 1 2 3 4 5 6 7 8; do [ "$(imagens)" = 0 ] && break; sete 13 "command down"; sleep 0.5; done; sleep 1.5; olhe "E. imagens fechadas uma a uma (⌘W)"
laudo
for espera in 6 9; do
  laudo; open "isix://?methodName=DisplayStudy&AccessionNumber=PL03261229"; sleep $espera; laudo
  rato clique @3200,500; l=""; for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14; do l="$l $(rato avista TextEdit laudo | cut -c1-5)"; sleep 0.25; done
  echo "F. clique $espera s depois do link:$l"; fechar; sleep 1
done
abrir PL03261229 6; sleep 8; rato clique "$(na_imagem t1_mprage_sag_p2_iso 64 64)"; sleep 1; menu "Visualizador 3D" "MPR 3D"; sleep 14
rato janelas | grep -i mpr | cut -c1-90; laudo; olhe "H. MPR aberto"; rato clique @3200,500; sleep 2.5; olhe "H. clique no MPR"; fotos l2-mpr
anota
