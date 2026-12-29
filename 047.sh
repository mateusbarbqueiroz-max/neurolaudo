source "$RUNNER_TEMP/passos/compilar.sh"; frente; fechar
abrir PL07261229 3; sleep 2; foto k1; rato janelas | grep "camada 0" | head -8
fechar
open "isix://?methodName=DisplayStudy&AccessionNumber=PL05261229"; sleep 1.6; open "isix://?methodName=DisplayStudy&AccessionNumber=PL07261229"; sleep 1.5; foto k2; sleep 4; foto k3; sleep 3; foto k4; rato janelas | grep "camada 0" | head -12
registro 1m | tail -12
/usr/bin/log show --last 1m --style compact --predicate 'process CONTAINS "IsiX"' 2>/dev/null | grep -iE "DisplayStudy|URL|link|PL0" | cut -c1-220 | tail -12
