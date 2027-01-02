laudo() { osascript -e 'tell application "System Events" to tell process "TextEdit"' -e 'set frontmost to true' -e 'perform action "AXRaise" of window "laudo.txt"' -e 'end tell' >/dev/null; sleep 1; }
avista() { rato avista TextEdit laudo | cut -c1-5; }
agora() { perl -MTime::HiRes=time -MPOSIX=strftime -e '$t=time; printf "%s.%d", strftime("%H:%M:%S", localtime $t), ($t-int $t)*10'; }
for espera in 7 11 15 20; do
  fechar; sleep 2; laudo
  echo "== link às $(agora)"; open "isix://?methodName=DisplayStudy&AccessionNumber=PL03261229"; sleep $espera
  laudo; echo "antes do clique, $espera s depois ($(agora)): $(avista)"
  rato clique @3200,500; l=""
  for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14; do l="$l $(agora | cut -c7-):$(avista)"; sleep 0.25; done
  echo "   $l"
done
log show --last 4m --style compact --predicate 'eventMessage CONTAINS "protocolo" OR eventMessage CONTAINS "rotocolo"' 2>/dev/null | grep -i neurolaudo | cut -c1-24,80-220 | tail -12
