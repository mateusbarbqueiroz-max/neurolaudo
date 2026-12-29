# Com o cursor em outro programa (o papel do Laudite): a roda rola as imagens? As janelas que abrem roubam o teclado?
frente; teclar n; sleep 0.3; teclar n; sleep 1.5; fechar; abrir PL03261229 6
menu "Visualizador 2D|2D Viewer" "Área da tela|Screen Area" "Dois terços à esquerda|Left Two Thirds"; sleep 5
open -a TextEdit; sleep 4
/usr/bin/osascript <<'EOF'
tell application "TextEdit"
  if (count of documents) is 0 then make new document
  set bounds of front window to {1300, 60, 1900, 900}
  activate
end tell
EOF
sleep 1.5; foto lado; foco; rato janelas | head -12
rato rolar @400,400,-1,6; sleep 2; foto lado-rolado; foco
teclar "ditando com as imagens ao lado"; sleep 1.5; foto lado-texto; foco
diario 1m 6
