# A tela de ajustes dos monitores, em português, e a busca no PACS aberta junto da lista.
ordem() { "$RUNNER_TEMP/ordem" "$@"; }
laudo() { osascript -e 'tell application "System Events" to set frontmost of process "TextEdit" to true'; sleep 1.5; }
echo "== busca no PACS aberta no monitor 1, depois o laudo, depois um clique na imagem"
frente; menu "Rede" "Consultar e recuperar"; sleep 3; ordem | grep "^IsiX" | grep "| 0,\|| [0-9]*,[0-9]* " | awk -F ' [|] ' '{ split($4, p, ","); if (p[1] + 0 < 1900) print "   " $0 }'
laudo; echo "   antes: $(ordem avista TextEdit)"; rato clique @2300,900; sleep 1.5; echo "   depois: $(ordem avista TextEdit)"
ordem | awk -F ' [|] ' '{ split($4, p, ","); if (p[1] + 0 < 1900) print "   " $0 }'
echo "== Ajustes… > Janelas e telas"
frente; menu "IsiX DICOM Viewer" "Ajustes"; sleep 3
osascript 2>&1 <<'EOF'
tell application "System Events" to tell process "IsiX DICOM Viewer"
  set saida to ""
  repeat with w in windows
    set saida to saida & (name of w as text) & linefeed
  end repeat
  return saida
end tell
EOF
fotos d3-ajustes
