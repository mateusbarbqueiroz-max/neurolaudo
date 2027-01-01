ordem() { "$RUNNER_TEMP/ordem" "$@"; }
ID=thalesmms.isis.workstation
laudo() { osascript -e 'tell application "System Events" to set frontmost of process "TextEdit" to true'; sleep 1.5; }
abrir PL03261229 6; sleep 3
for modo in nada ordem antes nivel; do
  defaults write $ID NeuroLaudoEnsaio $modo; laudo
  echo "=== modo $modo: $(ordem avista TextEdit)"
  ("$RUNNER_TEMP/vigia" TextEdit 3 > "$RUNNER_TEMP/v.txt" &); sleep 0.6
  rato clique @2300,900; sleep 3; cat "$RUNNER_TEMP/v.txt"; ordem avista TextEdit; echo "foco $(foco)"
  registro 1m | grep "ensaio" | tail -9
done
