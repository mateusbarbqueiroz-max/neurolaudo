ordem() { "$RUNNER_TEMP/ordem" "$@"; }
CO="control down, option down"
laudo() { osascript -e 'tell application "System Events" to set frontmost of process "TextEdit" to true'; sleep 1.5; }
echo "== 8. laudo em tela cheia no monitor 1"; laudo; sete 3 "control down, command down"; sleep 3; ordem | head -4; fotos d6-cheia
echo "clique na imagem"; rato clique @2300,900; sleep 2.5; echo "   $(ordem avista TextEdit); foco: $(foco)"; ordem | head -4
echo "volta ao laudo"; laudo; sleep 1; echo "   $(ordem avista TextEdit); foco: $(foco)"
echo "exame pelo link"; open "isix://?methodName=DisplayStudy&AccessionNumber=PL03261229"; sleep 12; echo "   $(ordem avista TextEdit); foco: $(foco)"; ordem | head -6; fotos d6-link
laudo; echo "concluir"; sete 7 "$CO"; sleep 5; echo "   $(ordem avista TextEdit); foco: $(foco)"; ordem | head -4
laudo; sete 3 "control down, command down"; sleep 3; ordem | head -4
