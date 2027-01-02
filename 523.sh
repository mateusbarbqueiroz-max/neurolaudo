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

fechar_isix
for k in NonViewerScreenIdentities NonViewerScreens ReserveScreenForDB; do defaults delete "$ID" $k; done
abrir_isix; sleep 2
# Como o IsiX vem de fábrica: a lista em um monitor, as imagens no outro. O laudo e a página do PACS (dois textos, lado a lado) ficam por
# cima da lista, e o IsiX a punha na frente dos dois a cada exame que chegava e a cada clique em uma imagem.
textos_a_vista() {
  local a b; a="$(rato avista TextEdit laudo)"; b="$(rato avista TextEdit pacs)"; echo "laudo: $a; PACS: $b"
  [[ "$a" == "100 %"* && "$b" == "100 %"* ]]
}
lista_a_vista() { local a; a="$(rato avista "IsiX DICOM Viewer" "$(basename "$BANCO")")"; echo "lista: $a"; [[ "$a" == "100 %"* ]]; }
na_tela_das_imagens() {
  local l; l="$(rato janelas | grep "^$1 |" | head -1)"; echo "${l:-sem a janela $1}"
  awk -F ' [|] ' -v borda="$BORDA" '{ split($3, p, ","); exit !(NF == 3 && p[1] + 0 >= borda) }' <<< "$l"
}
fechar; echo "Página do PACS" > "$RUNNER_TEMP/pacs.txt"; open -a TextEdit "$RUNNER_TEMP/pacs.txt"; sleep 2
texto laudo.txt 0 31 $((BORDA / 2)) 600; texto pacs.txt $((BORDA / 2)) 31 $((BORDA / 2)) 600; laudo
abrir PL03261229 6; sleep 4
screencapture -x "$SAIDA/12e-laudo-1.png" "$SAIDA/12e-laudo-2.png" || echo "captura falhou"
conferir "laudo em um monitor: o exame que chega não o cobre com a lista" textos_a_vista
laudo; rato clique "$(na_imagem t2_tirm 64 64)"; sleep 2.5
conferir "laudo em um monitor: o clique em uma imagem não o cobre" textos_a_vista
laudo; frente; sleep 2
conferir "laudo em um monitor: pelo Dock, a lista de exames aparece" lista_a_vista
# O primeiro botão da barra das imagens chama a lista e, com ⇧, não as fecha. Logo depois de um clique em uma imagem, ela não pode sumir.
laudo; rato clique "$(na_imagem t2_tirm 64 64)"; sleep 0.3; rato clique "@$((BORDA + 57)),51" shift; sleep 2.5
lista_e_imagens() { lista_a_vista && [ "$(imagens)" = 7 ]; }
conferir "laudo em um monitor: ⇧ com o botão Banco de dados mostra a lista e deixa as imagens" lista_e_imagens
laudo; sete 14 "$CO"; sleep 2
conferir "laudo em um monitor: as escalas saem no das imagens" na_tela_das_imagens "Escalas visuais"
# Arrastadas pelo título, elas abrem ali também depois de fechar o IsiX: o macOS as levava para o monitor do laudo.
lugar_das_escalas() { rato janelas | sed -n 's/^Escalas visuais | camada [0-9]* | \([0-9]*,[0-9]*\) .*/\1/p' | head -1; }
DE="$(lugar_das_escalas)"; x=${DE%,*}; y=${DE#*,}
rato linha "@$((x + 200)),$((y + 10)),$((x - 100)),$((y - 90))"; sleep 1.5
ARRASTADAS="$(lugar_das_escalas)"; echo "escalas: de $DE para $ARRASTADAS"
sete 53; sleep 1; sete 7 "$CO"; sleep 4
conferir "laudo em um monitor: concluir devolve a vez a ele, sem cobrir a página do PACS" textos_a_vista
conferir "laudo em um monitor: depois de concluir, o cursor está nele" test "$(foco)" = TextEdit
fechar_isix; abrir_isix; sleep 2
abrir PL03261229 6; sleep 3; laudo; sete 14 "$CO"; sleep 2
mesmo_lugar() { local agora; agora="$(lugar_das_escalas)"; echo "antes: $DE; arrastadas: $1; agora: $agora"; [ -n "$1" ] && [ "$1" != "$DE" ] && [ "$agora" = "$1" ]; }
conferir "as escalas abrem onde foram deixadas, também depois de fechar o IsiX" mesmo_lugar "$ARRASTADAS"
sete 53
frente
FIMDOIS
bash "$RAIZ/mac/teste/p2.sh" 2>&1 | tail -60
