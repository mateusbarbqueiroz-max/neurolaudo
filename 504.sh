CO="control down, option down"; ID=thalesmms.isis.workstation
laudo() { osascript -e 'tell application "System Events" to set frontmost of process "TextEdit" to true'; sleep 1.5; }
guardado() { defaults read $ID 2>/dev/null | grep "NSWindow Frame NeuroLaudo" | sed 's/^/   /'; }
escalas() { sete 14 "$CO"; sleep 2; echo "   $1: $(rato janelas | grep '^Escalas')"; sete 53; sleep 1.5; }
echo "guardado agora:"; guardado
laudo; escalas "nenhum exame na tela"; guardado
abrir PL03261229 6; sleep 4; laudo; escalas "exame na tela, laudo na frente"; guardado
rato clique @2300,900; sleep 1.5; escalas "IsiX na frente"; guardado
fechar_isix; defaults delete $ID "NSWindow Frame NeuroLaudoEscalas"; abrir_isix; sleep 2
echo "posição apagada:"; guardado
laudo; escalas "nenhum exame na tela"; guardado
abrir PL03261229 6; sleep 4; laudo; escalas "exame na tela, laudo na frente"; guardado
