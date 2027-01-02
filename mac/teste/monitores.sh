#!/bin/bash
# Dois monitores, com imagens nos dois: uma etapa de isix.yml. Os servidores do GitHub só têm uma tela; a segunda é virtual (tela.m).
# Precisa de APP, RATO e RUNNER_TEMP, e dos exames sintéticos rm-encefalo e rm-encefalo-anterior em $RUNNER_TEMP/monitores,
# rm-lombar-curva em $RUNNER_TEMP/retina e rm-3d, rm-3d-gd e os anteriores deles em $RUNNER_TEMP/mpr.
aqui="$(cd "$(dirname "$0")" && pwd)"
RAIZ="${RAIZ:-$(cd "$aqui/../.." && pwd)}"
BANCO="${BANCO:-$RUNNER_TEMP/banco}"
source "$aqui/ui.sh"
source "$aqui/passos.sh"
CO="control down, option down"

fechar_isix
telas="$(segunda_tela 2560 1440)"; echo "$telas"
if [[ "$telas" != "tela virtual"* ]]; then
  echo "::warning::este Mac não aceitou a segunda tela: o uso com dois monitores não foi conferido"
  echo "SEM VER dois monitores: este Mac não aceitou a segunda tela" | tee -a "${SAIDA:-.}/conferencias.txt"
  exit 0
fi
BORDA=$(rato telas | sed -n 's/^tela .*: 0,0 \([0-9]*\)x.*principal.*/\1/p' | head -1)

# Ajustes… > Janelas e telas: as imagens em todos os monitores. De fábrica, o da lista de exames fica sem elas.
ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/Info.plist")"
defaults write "$ID" NonViewerScreenIdentities -dict
defaults write "$ID" NonViewerScreens -array
defaults write "$ID" ReserveScreenForDB -bool NO
defaults write "$ID" NeuroLaudoTeclasNoLaudo -bool YES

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
# O par está na segunda tela, e o laudo continua à vista na primeira?
par_na_segunda() {
  local a b; a="$(janela t2_tirm)"; b="$(janela "Ax T2 FLAIR")"; echo "atual: $a; anterior: $b"
  awk -v borda="$BORDA" '{ exit !(NF == 8 && $1 >= borda && $5 >= borda) }' <<< "$a $b" && laudo_a_vista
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
tela_cheia() {
  osascript -e 'tell application "TextEdit" to activate' >/dev/null; sleep 3
  osascript -e "tell application \"System Events\" to tell process \"TextEdit\" to set value of attribute \"AXFullScreen\" of window \"laudo.txt\" to $1" >/dev/null
  sleep 4
}
# Espera a janela de uma série aparecer, e as outras pararem.
espera() { local i; for i in $(seq 1 30); do [ -n "$(janela "$1")" ] && break; sleep 0.5; done; sleep 4; }

abrir_isix
open -a "$APP" "$RUNNER_TEMP/monitores"/*/ || echo "open falhou"
for i in $(seq 1 12); do sleep 1; clicar_isix "Copiar links" | grep "^clicado" && break; done
sleep 14
fechar

abrir PL03261229 6
# O macOS só avisa que o monitor ativo mudou segundos depois; antes do conserto, era aí que a outra janela tomava a vez.
sleep 5
screencapture -x "$SAIDA/12-dois-monitores-1.png" "$SAIDA/12-dois-monitores-2.png" || echo "captura falhou"
conferir "dois monitores: o exame abre repartido entre os dois" repartidas 7
conferir "dois monitores: a primeira série fica ativa" esta_ativa t2_tirm
ANTES="$(lugares)"

sete 32 "$CO"; espera "Ax T2 FLAIR"
screencapture -x "$SAIDA/12a-comparacao-1.png" "$SAIDA/12a-comparacao-2.png" || echo "captura falhou"
conferir "dois monitores: U põe os dois exames lado a lado, sem mexer no outro monitor" par_ao_lado "$ANTES"
conferir "dois monitores: a série atual fica ativa ao lado da anterior" esta_ativa t2_tirm
sete 32 "$CO"; sleep 8
conferir "dois monitores: U de novo devolve cada janela ao lugar" iguais "$ANTES"
conferir "dois monitores: a série que se lia continua ativa" esta_ativa t2_tirm

echo "Laudo de teste" > "$RUNNER_TEMP/laudo.txt"
open -a TextEdit "$RUNNER_TEMP/laudo.txt"; sleep 3
sete 32 "$CO"; espera "Ax T2 FLAIR"
sete 32 "$CO"; sleep 8
conferir "com o laudo na frente, a série que se lia continua valendo" primeira t2_tirm
conferir "com o laudo na frente, U devolve cada janela ao lugar" iguais "$ANTES"
conferir "com o laudo na frente, o cursor continua nele" test "$(foco)" = TextEdit
# O laudo por cima da primeira tela, onde está a série que se lia: o par não pode aparecer embaixo dele.
texto laudo.txt 0 31 $((BORDA - 20)) 650; laudo
sete 32 "$CO"; espera "Ax T2 FLAIR"
conferir "imagens nos dois monitores: com o laudo por cima de um, U põe os dois exames no outro" par_na_segunda
sete 32 "$CO"; sleep 8
conferir "imagens nos dois monitores: U de novo devolve cada janela ao lugar, também embaixo do laudo" iguais "$ANTES"
# Com o laudo em tela cheia, U vale para outra série. As duas ficavam marcadas como ativas, e depois o clique na primeira não fazia nada.
tela_cheia true; sete 32 "$CO"; sleep 8; sete 32 "$CO"; sleep 6; tela_cheia false; frente; sleep 2
rato clique "$(na_imagem t2_tirm 64 64)"; sleep 2
conferir "depois de teclas com o laudo na frente, o clique em uma série a deixa ativa" esta_ativa t2_tirm
# Um clique só muda a tela em que foi dado.
texto laudo.txt $((BORDA / 2)) 150 $((BORDA / 2 - 20)) 500
laudo; rato clique "$(lugares | na_segunda | head -1 | awk -F ' [|] ' '{ split($3, p, /[, x]/); printf "@%d,%d", p[1] + p[3] / 2, p[2] + p[4] / 2 }')"; sleep 2.5
conferir "imagens nos dois monitores: o clique em um deles não cobre o laudo no outro" laudo_a_vista
rato clique "@$((BORDA / 4)),400"; sleep 2.5
conferir "imagens nos dois monitores: o clique no monitor do laudo mostra as imagens dali" laudo_coberto
frente

# A tela de um MacBook, Retina (escala 2), com as imagens só nela. No MPR o IsiX não diz a escala: com o laudo na frente, os nomes dos
# discos saíam com metade do tamanho. A captura é comparada com a do IsiX na frente, contando os pontos da cor deles.
amarelos() {
  screencapture -x "$RUNNER_TEMP/comum.png" "$1" || echo "captura falhou" >&2
  python - "$1" <<'PY'
import sys
import numpy as np
from PIL import Image
r, g, b = np.asarray(Image.open(sys.argv[1]).convert("RGB")).astype(int).transpose(2, 0, 1)
print(int(((r > 200) & (g > 190) & (g < 240) & (b > 40) & (b < 150) & (r - b > 90)).sum()))
PY
}
# O MPR tem dois planos à esquerda e um à direita, do mesmo tamanho de tela em qualquer Mac: um passo da roda em cada lado redesenha todos.
redesenhar() {
  rato rolar "@$((BORDA + 380)),760,3,1"; sleep 2; rato rolar "@$((BORDA + 1130)),560,3,1"; sleep 2
}
do_mesmo_tamanho() { echo "pontos da cor dos nomes: $1 com o IsiX na frente, $2 com o laudo"; [ "$1" -gt 1500 ] && [ "$2" -gt $(($1 * 7 / 10)) ]; }

fechar_isix
telas="$(segunda_tela retina 1512 982)"; echo "$telas"
if [[ "$telas" != "tela virtual"* ]]; then
  echo "SEM VER tela Retina: este Mac não a aceitou" | tee -a "${SAIDA:-.}/conferencias.txt"
  exit 0
fi
defaults delete "$ID" NonViewerScreenIdentities; defaults delete "$ID" NonViewerScreens; defaults delete "$ID" ReserveScreenForDB
abrir_isix
open -a "$APP" "$RUNNER_TEMP/retina"/*/ || echo "open falhou"
for i in $(seq 1 12); do sleep 1; clicar_isix "Copiar links" | grep "^clicado" && break; done
# Sozinho na tela, o exame que chega se abre; o axial T1 é a última janela.
for i in $(seq 1 60); do [ -n "$(janela t1_tse_tra)" ] && break; sleep 1; done; sleep 6
sete 15 "$CO"; sleep 2
for d in "80.2 112.2" "69.4 91" "61.9 68.3" "58 44.8" "57.9 21"; do rato clique "$(na_imagem t2_tse_sag $d)" || true; sleep 1; done
rato tecla 36; sleep 2
screencapture -x "$RUNNER_TEMP/comum.png" "$SAIDA/12b-retina.png" || echo "captura falhou"
conferir "tela Retina: os discos clicados ganham os nomes" anotado 1m 'niveis-coluna: L1-L2 a L5-S1'
menu "Visualizador 3D" "MPR 3D"; sleep 14
redesenhar; NA_FRENTE=$(amarelos "$SAIDA/12c-retina-mpr.png")
open -a TextEdit "$RUNNER_TEMP/laudo.txt"; sleep 3
osascript -e 'tell application "System Events" to set position of window 1 of process "TextEdit" to {100, 100}'; sleep 1
redesenhar; COM_O_LAUDO=$(amarelos "$SAIDA/12d-retina-laudo-na-frente.png")
conferir "tela Retina: no MPR, os nomes têm o mesmo tamanho com o laudo na frente" do_mesmo_tamanho "$NA_FRENTE" "$COM_O_LAUDO"
frente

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
# Chamada logo depois de um clique em uma imagem, ela não pode voltar para baixo do laudo. Pelo menu: nesta tela, estreita, o botão «Banco de
# dados» da barra das imagens fica escondido no ».
laudo; rato clique "$(na_imagem t2_tirm 64 64)"; sleep 0.3; menu "Arquivo" "Mostrar janela do banco de dados"; sleep 2.5
lista_e_imagens() { lista_a_vista && [ "$(imagens)" = 7 ]; }
conferir "laudo em um monitor: chamada pelo menu, a lista aparece e as imagens ficam" lista_e_imagens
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
# Na lista fica selecionada a miniatura de uma das séries que estavam na tela, e é por ela que o IsiX reabre o exame.
abrir PL03261229 6; sleep 4
conferir "o exame reaberto logo depois de concluído começa de novo pela primeira série" esta_ativa t2_tirm
# No MPR o que se lê é o ponto da cruz, arrastada aqui da linha média até a lesão: o corte do meio do exame anterior é o 20.
rato clique "$(na_imagem t1_mprage_sag_p2_iso 64 64)"; sleep 1.5; menu "Visualizador 3D" "MPR 3D"; sleep 14
read -r x y passo <<< "$(rato telas | sed -n "s/^tela [0-9]*: $BORDA,\([-0-9]*\) \([0-9]*\)x\([0-9]*\)\$/\1 \2 \3/p" |
  awk -v b="$BORDA" '{ print b + int($2 * 3 / 4), $1 + int(($3 + 146) / 2), int(($3 - 146) * 11 / 100) }')"
rato linha "@$x,$y,$((x - passo)),$y"; sleep 2; laudo; sete 32 "$CO"; sleep 9
no_ponto_da_cruz() {
  local corte; corte="$(registro 1m | sed -n 's/.*comparação: corte \([0-9]*\) de 38.*/\1/p' | tail -1)"; echo "corte do exame anterior: ${corte:-nenhum}"
  [ -n "$corte" ] && [ "$corte" -ge 23 ]
}
conferir "no MPR, com o laudo na frente, U compara no ponto da cruz" no_ponto_da_cruz
sete 32 "$CO"; sleep 6
conferir "U de novo devolve o MPR à frente" primeira "MPR"
sete 7 "$CO"; sleep 4

# Y: o ponteiro na lesão de um FLAIR de 5 mm, e o MPR do T1 3D do exame abre com a cruz nela. Com a comparação na tela, abrem os dos dois
# exames, no mesmo ponto e na mesma inclinação (a cabeça estava 14 graus mais fletida no anterior).
frente; open -a "$APP" "$RUNNER_TEMP/mpr"/*/ || echo "open falhou"
for i in $(seq 1 12); do sleep 1; clicar_isix "Copiar links" | grep "^clicado" && break; done
sleep 8; fechar; abrir PL17261229 3; sleep 4
cruz_no_ponto() {
  local r; r="$(registro 1m | grep "MPR com a cruz a" | tail -1)"; echo "${r:-sem o registro da cruz}"
  grep -q "a 0,[0-2] mm do ponto apontado" <<< "$r" && primeira "MPR: t1_mprage"
}
laudo; rato mover "$(na_imagem t2_tirm 41 69)"; sleep 0.5; sete 16 "$CO"; sleep 10
screencapture -x "$RUNNER_TEMP/comum.png" "$SAIDA/12f-mpr-apontado.png" || echo "captura falhou"
conferir "Y: do FLAIR, o MPR do T1 3D abre com a cruz no ponto apontado" cruz_no_ponto
conferir "Y com o laudo na frente: o cursor continua nele" test "$(foco)" = TextEdit
sete 16 "$CO"; sleep 4
conferir "Y de novo volta às séries" primeira t2_tirm
rato clique "$(na_imagem t1_mprage 64 64)"; sleep 1.5; sete 32; espera "Ax T1 BRAVO"
rato mover "$(na_imagem t1_mprage 69 56)"; sleep 0.5; sete 16; sleep 20
screencapture -x "$RUNNER_TEMP/comum.png" "$SAIDA/12g-mpr-dos-dois.png" || echo "captura falhou"
mpr_lado_a_lado() {
  local r l; r="$(registro 1m | grep "MPR dos dois exames a" | tail -1)"; echo "${r:-sem o registro do par}"
  l="$(rato janelas | grep "^MPR: .*| camada 0 |" | sort -u)"; echo "$l"
  grep -q "a 0,[0-3] mm e 0,[0-2] graus um do outro.*imagens iguais" <<< "$r" && [ "$(na_segunda <<< "$l" | grep -c .)" = 2 ] && [ "$(cobertas <<< "$l")" = 0 ]
}
conferir "Y com a comparação na tela: os MPR dos dois exames lado a lado, no mesmo ponto e na mesma inclinação" mpr_lado_a_lado
sete 16; sleep 4
conferir "Y de novo volta aos dois exames" primeira t1_mprage
sete 16; sleep 4; sete 32; sleep 7
conferir "U encerra a comparação e deixa o MPR do exame atual" primeira "MPR: t1_mprage"
largura_do_mpr() { rato janelas | sed -n 's/^MPR: t1_mprage.* | camada 0 | .* \([0-9]*\)x[0-9]*$/\1/p' | head -1; }
LARGO="$(largura_do_mpr)"; sete 45; sleep 0.6; sete 45; sleep 4
mpr_ao_lado_do_painel() {
  local l; l="$(rato janelas | grep -E "^MPR: t1_mprage.*camada 0|^NeuroLaudo .*camada 3")"; echo "$l"
  [ "$(grep -c "^NeuroLaudo" <<< "$l")" = 1 ] && [ "$(cobertas <<< "$l")" = 0 ] && primeira "MPR: t1_mprage"
}
conferir "painel de teclas com o MPR na frente: os dois lado a lado, e o MPR continua à vista" mpr_ao_lado_do_painel
sete 45; sleep 0.6; sete 45; sleep 4
mpr_largo() { local l; l="$(largura_do_mpr)"; echo "antes $LARGO, agora $l"; [ -n "$l" ] && [ "$l" = "$LARGO" ] && primeira "MPR: t1_mprage"; }
conferir "sem o painel, o MPR volta à largura de antes" mpr_largo
# A janela que passa a outra série solta o MPR, e o IsiX não o fecha mais, nem com o exame.
sete 16; sleep 4; sete 32; espera "Ax T1 BRAVO"; sete 124 "command down"; sleep 8
conferir "outra sequência nos dois exames: o MPR da que saiu não fica por trás" quantos_mpr 0
sete 7 "$CO"; sleep 4
conferir "exame concluído: nenhum MPR dele fica na tela" quantos_mpr 0
# O anterior só tem o T1 com contraste em 5 mm, e o T1 3D dele é sem contraste e de outro plano: no MPR, é o 3D que entra.
abrir PL20261229 3; sleep 6
rato mover "$(na_imagem t2_tirm 41 69)"; sleep 0.5; sete 16; sleep 10; sete 32; sleep 18
screencapture -x "$RUNNER_TEMP/comum.png" "$SAIDA/12h-mpr-sem-contraste.png" || echo "captura falhou"
com_o_3d_do_anterior() { rato janelas | grep -q "^MPR: Ax T1 BRAVO.*| camada 0 |" && mpr_lado_a_lado; }
conferir "U no MPR: entra o T1 3D do anterior, sem contraste e de outro plano, no mesmo ponto" com_o_3d_do_anterior
sete 32; sleep 7
conferir "U de novo: só o MPR do exame atual" quantos_mpr 1
sete 7 "$CO"; sleep 4

fechar_isix; abrir_isix; sleep 2
abrir PL03261229 6; sleep 3; laudo; sete 14 "$CO"; sleep 2
mesmo_lugar() { local agora; agora="$(lugar_das_escalas)"; echo "antes: $DE; arrastadas: $1; agora: $agora"; [ -n "$1" ] && [ "$1" != "$DE" ] && [ "$agora" = "$1" ]; }
conferir "as escalas abrem onde foram deixadas, também depois de fechar o IsiX" mesmo_lugar "$ARRASTADAS"
sete 53

# O laudo em tela cheia: sem imagens abertas, o macOS trocava a tela cheia pela lista a cada exame que chegava.
laudo_inteiro() { local a; a="$(rato avista TextEdit laudo)"; echo "laudo: $a; na frente: $(foco)"; [[ "$a" == "100 %"* ]]; }
# Um clique de verdade no ícone do IsiX, no monitor das imagens: o ponteiro na beirada de baixo mostra o Dock ali.
no_dock() {
  local meio base passo icone x y l a
  read -r meio base <<< "$(rato telas | sed -n "s/^tela [0-9]*: $BORDA,\([-0-9]*\) \([0-9]*\)x\([0-9]*\)\$/\1 \2 \3/p" | awk -v b="$BORDA" '{ print b + int($2 / 2), $1 + $3 }')"
  for passo in 140 40 2 1 1; do rato mover "@$meio,$((base - passo))"; sleep 0.4; done; sleep 1.5
  # Enquanto o Dock sobe, o ícone ainda está para fora da tela, e o clique cairia no nada.
  for passo in 1 2 3 4 5 6 7 8; do
    icone="$(osascript -e 'tell application "System Events" to tell process "Dock" to get {position, size} of UI element "IsiX DICOM Viewer" of list 1' 2>&1 | tr -d ' ')"
    IFS=, read -r x y l a <<< "$icone"; echo "ícone no Dock: $icone"
    [ -n "$a" ] && [ "$x" -ge "$BORDA" ] && [ $((y + a)) -le "$base" ] && { rato clique "@$((x + l / 2)),$((y + a / 2))"; return; }
    sleep 0.5
  done
}
fechar; osascript -e 'tell application "System Events" to tell process "TextEdit" to click (first button of window "pacs.txt" whose subrole is "AXCloseButton")' >/dev/null
tela_cheia true; rato clique "@$((BORDA / 2)),500"; sleep 0.3; abrir PL03261229 6; sleep 3
conferir "laudo em tela cheia: o exame que chega não o troca pela lista" laudo_inteiro
sete 7 "$CO"; sleep 4
conferir "laudo em tela cheia: concluir devolve a vez a ele" laudo_inteiro
no_dock; sleep 3
conferir "laudo em tela cheia: pelo Dock, sem imagens, a lista de exames aparece" lista_a_vista
tela_cheia false
frente
