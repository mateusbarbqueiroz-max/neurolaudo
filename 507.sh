CO="control down, option down"
osascript -e 'tell application "System Events" to tell process "TextEdit" to set size of window "laudo.txt" to {1920, 1040}' >/dev/null
laudo() { osascript -e 'tell application "System Events" to tell process "TextEdit"' -e 'set frontmost to true' -e 'perform action "AXRaise" of window "laudo.txt"' -e 'end tell' >/dev/null; sleep 1; }
olhe() { echo "   $1: $(rato avista TextEdit laudo); foco: $(foco); $(imagens) imagens"; }
sete 45 "$CO"; sleep 1; fechar; laudo
for a in PL03261229 PL01261229 PL13261229; do
  echo "== $a"; open "isix://?methodName=DisplayStudy&AccessionNumber=$a"; sleep 13; olhe "link"; laudo
  sete 32 "$CO"; sleep 7; olhe "U"; sete 32 "$CO"; sleep 4; olhe "U de novo"
  sete 40 "$CO"; sleep 4; olhe "K"; sete 17 "$CO"; sleep 1.5; olhe "T"
  sete 7 "$CO"; sleep 3; olhe "X"; [ "$(imagens)" -gt 0 ] && { sete 7 "$CO"; sleep 3; olhe "X de novo"; }
done
sete 35 "$CO"; sleep 13; olhe "P"; sete 7 "$CO"; sleep 3; olhe "X"
registro 4m | tail -30
