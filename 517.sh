ID=thalesmms.isis.workstation; L="$(basename "$BANCO")"
laudo() { osascript -e 'tell application "System Events" to tell process "TextEdit"' -e 'set frontmost to true' -e 'perform action "AXRaise" of window "laudo.txt"' -e 'end tell' >/dev/null; sleep 1.5; }
olhe() { echo "   $1: laudo $(rato avista TextEdit laudo | cut -c1-5); lista $(rato avista "IsiX DICOM Viewer" "$L" | cut -c1-5); foco: $(foco)"; }
fechar_isix; for k in NonViewerScreenIdentities NonViewerScreens ReserveScreenForDB NeuroLaudoProva; do defaults delete $ID $k 2>/dev/null; done
abrir_isix; sleep 2
osascript -e 'tell application "System Events" to tell process "TextEdit"' -e 'set position of window "laudo.txt" to {0, 31}' -e 'set size of window "laudo.txt" to {1920, 1000}' -e 'end tell' >/dev/null
abrir PL03261229 6; sleep 8; laudo; olhe "começo"
rato clique @3200,500; sleep 2; olhe "clique na imagem"
laudo; olhe "de volta"; rato clique @1977,51; sleep 0.7; olhe "botão Banco de dados, direto do laudo"; sleep 2.5; olhe "3 s depois"; fotos k4-botao
rato clique @3200,500; sleep 2; olhe "clique na imagem em seguida"
rato clique @1977,51; sleep 2.5; olhe "botão, com o IsiX já na frente"
laudo; rato clique @3200,500; sleep 2; olhe "laudo e clique na imagem, a lista era a ativa"
log show --last 3m --style compact --predicate 'subsystem == "app.neurolaudo.isixplugin"' 2>/dev/null | grep -v "^Timestamp" | sed 's/^[0-9-]* //; s/ *[A-Za-z]* *IsiX[^]]*\] / /' | cut -c1-200 > registro.txt; wc -l registro.txt
