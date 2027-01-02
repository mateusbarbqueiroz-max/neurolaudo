ordem() { "$RUNNER_TEMP/ordem" "$@"; }
CO="control down, option down"
laudo() { osascript -e 'tell application "System Events" to set frontmost of process "TextEdit" to true'; sleep 1.5; }
sete 53; sleep 1; fechar
echo "== A. janela normal, outro paciente na tela, exame pelo link"; abrir PL02261229 1; sleep 3; laudo
open "isix://?methodName=DisplayStudy&AccessionNumber=PL03261229"; sleep 12; lugares; registro 15 | tail -6
echo "== B. tela cheia, nenhum exame na tela, exame pelo link"; fechar; laudo; sete 3 "control down, command down"; sleep 4
open "isix://?methodName=DisplayStudy&AccessionNumber=PL03261229"; sleep 12; lugares; registro 15 | tail -6
echo "== C. tela cheia, outro paciente na tela"; laudo; open "isix://?methodName=DisplayStudy&AccessionNumber=PL02261229"; sleep 12; lugares; registro 15 | tail -6
laudo; sete 3 "control down, command down"; sleep 3
