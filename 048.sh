source "$RUNNER_TEMP/passos/compilar.sh"; fechar
agora() { perl -MTime::HiRes=time -MPOSIX=strftime -e '$t=time; printf "%s.%03d\n", strftime("%H:%M:%S", gmtime $t), ($t-int $t)*1000'; }
open -a TextEdit; sleep 2.5; /usr/bin/osascript -e 'tell application "TextEdit" to make new document' >/dev/null; sleep 1; foto m0
abrir PL01261229 3; sleep 1; foto m1; echo "frente: $(/usr/bin/osascript -e 'tell application "System Events" to name of first process whose frontmost is true')"
meio 345 300 18; foto m2
echo "tecla N $(agora)"; teclar n; sleep 0.3; echo "tecla T $(agora)"; teclar t; sleep 1; echo "T: $(pbpaste)"
echo "tecla N $(agora)"; teclar n; sleep 0.3; echo "tecla X $(agora)"; teclar x; echo "depois do X $(agora)"; sleep 1; foto m3
echo "tecla N $(agora)"; teclar n; sleep 0.3; echo "tecla X $(agora)"; teclar x; echo "depois do X $(agora)"; sleep 2; foto m4
echo "frente: $(/usr/bin/osascript -e 'tell application "System Events" to name of first process whose frontmost is true')"
/usr/bin/log show --last 1m --style compact --info --debug --predicate 'subsystem CONTAINS "neurolaudo" OR subsystem CONTAINS "NeuroLaudo"' 2>/dev/null | cut -c1-200 | tail -12
