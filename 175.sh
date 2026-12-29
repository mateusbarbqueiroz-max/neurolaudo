# le N: espera o exame aparecer arrumado; conclui (duas vezes se avisar de série por abrir).
le() { local i; for i in $(seq 1 40); do sleep 0.7; [ "$(imagens)" -ge "$1" ] && break; done; sleep 2.5; echo "na tela às $(agora): $(imagens) janelas"; }
conclui() { teclar n; sleep 0.3; teclar x; sleep 2; if [ "$(imagens)" -gt 0 ]; then teclar n; sleep 0.3; teclar x; sleep 2.5; fi; echo "depois de concluir: $(imagens) janelas"; }
rato clique @400,594; sleep 0.6; sete 36; le 5; conclui; foto prox-1
sete 36; le 5; foto aberto-2; conclui; foto prox-2
diario 2m 14
