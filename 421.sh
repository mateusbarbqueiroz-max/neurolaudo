osascript -e 'tell application "TextEdit" to quit' >/dev/null 2>&1; fechar; sleep 1; echo "antes: $(imagens)"
tela2() { screencapture -x -t jpg "$1-0.jpg" "$1.jpg"; rm -f "$1-0.jpg"; }
agora; open "isix://?methodName=DisplayStudy&AccessionNumber=PL13261229"
for i in $(seq 1 60); do [ "$(imagens)" -gt 0 ] && break; sleep 0.15; done; echo "primeira janela: $(agora) ($(imagens))"
sete 15 "control down, option down"; echo "R apertada: $(agora) ($(imagens))"
for i in $(seq 1 12); do sleep 1; echo "$(agora) janelas: $(imagens)"; done; tela2 cedo
diario 1m 12
