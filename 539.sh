export APP RATO RAIZ BANCO RUNNER_TEMP; export SAIDA="$PWD"
cat > "$RAIZ/mac/teste/p2.sh" <<'FIMDOIS'
#!/bin/bash
# Dois monitores, com imagens nos dois: uma etapa de isix.yml. Os servidores do GitHub só têm uma tela; a segunda é virtual (tela.m).
# Precisa de APP, RATO e RUNNER_TEMP, e dos exames sintéticos rm-encefalo e rm-encefalo-anterior em $RUNNER_TEMP/monitores e
# rm-lombar-curva em $RUNNER_TEMP/retina.
aqui="$(cd "$(dirname "$0")" && pwd)"
RAIZ="${RAIZ:-$(cd "$aqui/../.." && pwd)}"
BANCO="${BANCO:-$RUNNER_TEMP/banco}"
source "$aqui/ui.sh"
source "$aqui/passos.sh"
CO="control down, option down"

BORDA=$(rato telas | sed -n 's/^tela .*: 0,0 \([0-9]*\)x.*principal.*/\1/p' | head -1); echo "primeira tela: $BORDA"
ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/Info.plist")"
# Das janelas de `lugares`, só as da segunda tela.
na_segunda() { awk -F ' [|] ' -v borda="$BORDA" '{ split($3, p, ","); if (p[1] + 0 >= borda) print }'; }
iguais() { local agora; agora="$(lugares)"; echo "$agora"; [ "$agora" = "$1" ]; }
# Há janelas nas duas telas, e nenhuma cobre outra? repartidas QUANTAS
repartidas() {
  local l n na2 c; l="$(lugares)"; echo "$l"; n=$(grep -c . <<< "$l"); na2=$(na_segunda <<< "$l" | grep -c .); c=$(cobertas <<< "$l")
  echo "$n janelas: $((n - na2)) na primeira tela, $na2 na segunda; $c cobertas"
  [ "$n" = "$1" ] && [ "$na2" -gt 0 ] && [ "$n" -gt "$na2" ] && [ "$c" = 0 ]
}
# O par está lado a lado na primeira tela, do mesmo tamanho, e as janelas da segunda não saíram do lugar?
par_ao_lado() {
  local a b; a="$(janela t2_tirm)"; b="$(janela "Ax T2 FLAIR")"; echo "atual: $a; anterior: $b"
  [ "$(lugares | na_segunda)" = "$(na_segunda <<< "$1")" ] || return 1
  awk -v borda="$BORDA" '{ d = $5 - $1 - $3; exit !(NF == 8 && $5 < borda && d * d < 100 && $2 == $6 && $4 == $8 && ($3 - $7) ^ 2 < 100) }' <<< "$a $b"
}
# A série está ativa no IsiX? Com outro programa na frente nenhuma está: vale a primeira da ordem.
esta_ativa() {
  local nome; nome="$(/usr/bin/osascript -e 'tell application "System Events" to tell process "IsiX DICOM Viewer" to get name of (value of attribute "AXFocusedWindow")' 2>&1)"
  echo "ativa: $nome"; [[ "$nome" == "$1"* ]]
}
primeira() { local nome; nome="$(rato janelas | grep "| camada 0 |" | grep -v "^ |" | head -1)"; echo "na frente: $nome"; [[ "$nome" == "$1"* ]]; }
# O laudo (um texto do TextEdit) na frente, e a página do PACS, se houver, também à vista.
laudo() {
  osascript -e 'tell application "System Events" to tell process "TextEdit"' -e 'set frontmost to true' \
    -e 'if exists window "pacs.txt" then perform action "AXRaise" of window "pacs.txt"' \
    -e 'perform action "AXRaise" of window "laudo.txt"' -e 'end tell' >/dev/null
  sleep 1.5
}
# Põe um texto neste lugar: texto JANELA X Y LARGURA ALTURA.
texto() {
  osascript -e 'tell application "System Events" to tell process "TextEdit"' -e "set position of window \"$1\" to {$2, $3}" \
    -e "set size of window \"$1\" to {$4, $5}" -e 'end tell' >/dev/null
}
laudo_a_vista() { local a; a="$(rato avista TextEdit laudo)"; echo "laudo: $a"; [[ "$a" == "100 %"* ]]; }
laudo_coberto() { ! laudo_a_vista; }
# Espera a janela de uma série aparecer, e as outras pararem.
espera() { local i; for i in $(seq 1 30); do [ -n "$(janela "$1")" ] && break; sleep 0.5; done; sleep 4; }


fechar_isix; segunda_tela retina 1512 982
for k in NonViewerScreenIdentities NonViewerScreens ReserveScreenForDB NeuroLaudoAncora; do defaults delete "$ID" $k 2>/dev/null; done
defaults write "$ID" NeuroLaudoTeclasNoLaudo -bool YES
BORDA=$(rato telas | sed -n 's/^tela .*: 0,0 \([0-9]*\)x.*principal.*/\1/p' | head -1); echo "BORDA $BORDA"
abrir_isix; sleep 2
osascript -e 'tell application "TextEdit" to activate' -e 'tell application "System Events" to tell process "TextEdit" to set value of attribute "AXFullScreen" of window 1 to false' >/dev/null 2>&1; sleep 4
echo "Laudo de teste" > "$RUNNER_TEMP/laudo.txt"; echo "Página do PACS" > "$RUNNER_TEMP/pacs.txt"; open -a TextEdit "$RUNNER_TEMP/laudo.txt" "$RUNNER_TEMP/pacs.txt"; sleep 3
texto laudo.txt 0 31 $((BORDA / 2)) 600; texto pacs.txt $((BORDA / 2)) 31 $((BORDA / 2)) 600; laudo
lista_a_vista() { local a; a="$(rato avista "IsiX DICOM Viewer" "$(basename "$BANCO")")"; echo "lista: $a"; [[ "$a" == "100 %"* ]]; }
# O laudo em tela cheia: sem imagens abertas, o macOS trocava a tela cheia pela lista a cada exame que chegava.
tela_cheia() {
  osascript -e 'tell application "TextEdit" to activate' \
    -e "tell application \"System Events\" to tell process \"TextEdit\" to set value of attribute \"AXFullScreen\" of window \"laudo.txt\" to $1" >/dev/null
  sleep 4
}
laudo_inteiro() { local a; a="$(rato avista TextEdit laudo)"; echo "laudo: $a; na frente: $(foco)"; [[ "$a" == "100 %"* ]]; }
# Um clique de verdade no ícone do IsiX, no monitor das imagens: o ponteiro na beirada de baixo mostra o Dock ali.
no_dock() {
  local meio base passo icone x y l a
  read -r meio base <<< "$(rato telas | sed -n "s/^tela [0-9]*: $BORDA,\([-0-9]*\) \([0-9]*\)x\([0-9]*\)\$/\1 \2 \3/p" | awk -v b="$BORDA" '{ print b + int($2 / 2), $1 + $3 }')"
  for passo in 140 40 2 1 1; do rato mover "@$meio,$((base - passo))"; sleep 0.4; done; sleep 1.5
  icone="$(osascript -e 'tell application "System Events" to tell process "Dock" to get {position, size} of UI element "IsiX DICOM Viewer" of list 1' 2>&1 | tr -d ' ')"
  IFS=, read -r x y l a <<< "$icone"; echo "ícone no Dock: $icone"
  [ -n "$a" ] && [ "$x" -ge "$BORDA" ] && [ "$y" -lt "$base" ] && rato clique "@$((x + l / 2)),$((y + a / 2))"
}
fechar; osascript -e 'tell application "TextEdit" to close (every document whose name is "pacs.txt")' >/dev/null
tela_cheia true; rato clique "@$((BORDA / 2)),500"; sleep 0.3; abrir PL03261229 6; sleep 3
conferir "laudo em tela cheia: o exame que chega não o troca pela lista" laudo_inteiro
sete 7 "$CO"; sleep 4
conferir "laudo em tela cheia: concluir devolve a vez a ele" laudo_inteiro
no_dock; sleep 3
conferir "laudo em tela cheia: pelo Dock, sem imagens, a lista de exames aparece" lista_a_vista
tela_cheia false
frente

echo "depois: $(osascript -e 'tell application "System Events" to tell process "TextEdit" to get value of attribute "AXFullScreen" of window 1' 2>&1)"

FIMDOIS
bash "$RAIZ/mac/teste/p2.sh" 2>&1 | grep -v "^0$"
