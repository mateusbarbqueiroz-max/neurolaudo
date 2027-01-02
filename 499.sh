ordem() { "$RUNNER_TEMP/ordem" "$@"; }
laudo() { osascript -e 'tell application "System Events" to set frontmost of process "TextEdit" to true'; sleep 1.5; }
conta() { lugares | grep -vc "Prefer\|Consulta/"; }
serie() { local t0=$SECONDS u=-1 n; while [ $((SECONDS - t0)) -lt $1 ]; do n=$(conta); [ "$n" != "$u" ] && echo "   $((SECONDS - t0)) s: $n janelas"; u=$n; sleep 0.5; done; }
# fecha a busca e os ajustes
osascript -e 'tell application "System Events" to tell process "IsiX DICOM Viewer"' -e 'repeat with w in (every window whose name starts with "Prefer" or name starts with "Consulta/")' -e 'click (first button of w whose subrole is "AXCloseButton")' -e 'end repeat' -e 'end tell' 2>&1 | tail -1
fechar; sleep 2
echo "== A. janela normal, outro paciente na tela, exame pelo link"; abrir PL02261229 1; sleep 6; laudo
open "isix://?methodName=DisplayStudy&AccessionNumber=PL03261229"; serie 32; lugares; registro 40 | tail -4
echo "== B. tela cheia, nenhum exame na tela, exame pelo link"; fechar; laudo; sete 3 "control down, command down"; sleep 4
open "isix://?methodName=DisplayStudy&AccessionNumber=PL03261229"; serie 32; lugares; registro 40 | tail -4
laudo; sete 3 "control down, command down"; sleep 3
