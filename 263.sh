rato clique 0.53,0.53
for i in $(seq 1 32); do rato tecla 124; done
sleep 2; teclar e; sleep 1
rato linha 0.59,0.565,0.60,0.575 0.41,0.565,0.42,0.575; sleep 1
printf "" | pbcopy; teclar g; sleep 2; foto area; pbpaste; echo
menu "ROI" "Excluir todos os ROIs desta série"; sleep 1
# A janela do tamanho da tela pequena do teste de segunda-feira.
/usr/bin/osascript -e 'tell application "System Events" to tell process "IsiX DICOM Viewer" to set size of front window to {905, 664}'; sleep 2
rato janelas | grep "camada 0" | cut -c1-90
teclar e; sleep 1
rato linha 0.59,0.565,0.60,0.575 0.41,0.565,0.42,0.575; sleep 1
printf "" | pbcopy; teclar g; sleep 2; foto area-pequena; pbpaste; echo
