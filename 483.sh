ordem() { "$RUNNER_TEMP/ordem" "$@"; }
# O laudo ocupa o monitor 1, na frente da lista.
echo "Laudo de teste" > "$RUNNER_TEMP/laudo.txt"; open -a TextEdit "$RUNNER_TEMP/laudo.txt"; sleep 3
osascript -e 'tell application "System Events" to tell process "TextEdit" to set position of window 1 to {0, 25}' -e 'tell application "System Events" to tell process "TextEdit" to set size of window 1 to {1024, 740}'
sleep 1; echo "antes: $(ordem avista TextEdit); na frente: $(foco)"
echo "== 1. exame que chega pelo link, com o laudo na frente"
open "isix://?methodName=DisplayStudy&AccessionNumber=PL03261229"; for i in $(seq 1 40); do [ "$(imagens)" -gt 5 ] && break; sleep 0.7; done; sleep 5
ordem avista TextEdit; echo "na frente: $(foco)"; ordem | head -14; fotos a2-link
echo "== 2. clico no laudo"
osascript -e 'tell application "System Events" to set frontmost of process "TextEdit" to true'; sleep 2
ordem avista TextEdit; echo "na frente: $(foco)"
echo "== 3. clico em uma imagem do monitor 2"
rato clique @2300,900; sleep 2
ordem avista TextEdit; echo "na frente: $(foco)"; ordem | head -12; fotos a2-clique
