CO="control down, option down"; ID=thalesmms.isis.workstation
laudo() { osascript -e 'tell application "System Events" to tell process "TextEdit"' -e 'set frontmost to true' -e 'perform action "AXRaise" of window "laudo.txt"' -e 'end tell' >/dev/null; sleep 1.5; }
olhe() { echo "   $1: $(rato avista TextEdit laudo); foco: $(foco); $(imagens) imagens"; }
fechar_isix
defaults write "$ID" NonViewerScreenIdentities -dict; defaults write "$ID" NonViewerScreens -array; defaults write "$ID" ReserveScreenForDB -bool NO
abrir_isix; sleep 2
osascript -e 'tell application "System Events" to tell process "TextEdit"' -e 'set position of window "laudo.txt" to {960, 150}' -e 'set size of window "laudo.txt" to {940, 600}' -e 'end tell' >/dev/null
laudo; open "isix://?methodName=DisplayStudy&AccessionNumber=PL03261229"; sleep 14; olhe "link (as imagens abrem por cima)"
laudo; rato clique @3200,500; sleep 2.5; olhe "clique no monitor 2"; fotos j1-clique
laudo; sete 32 "$CO"; sleep 7; olhe "U"; fotos j1-u; sete 32 "$CO"; sleep 5; olhe "U de novo"
sete 40 "$CO"; sleep 4; olhe "K"; sete 17 "$CO"; sleep 1.5; olhe "T"; sete 14 "$CO"; sleep 2; olhe "escalas"; rato janelas | grep "^Escalas"; sete 53; sleep 1
sete 7 "$CO"; sleep 4; olhe "X"; fotos j1-x
