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

# As janelas de imagem, com o lugar e o tamanho; `na_segunda`, só as da segunda tela.
lugares() { rato janelas | grep "| camada 0 |" | grep -v "^ |\|^myWindow\|^[^|]* DB |\|^NeuroLaudo" | sort; }
na_segunda() { awk -F ' [|] ' -v borda="$BORDA" '{ split($3, p, ","); if (p[1] + 0 >= borda) print }'; }
iguais() { local agora; agora="$(lugares)"; echo "$agora"; [ "$agora" = "$1" ]; }
# Há janelas nas duas telas, e nenhuma cobre outra? repartidas QUANTAS
repartidas() {
  lugares | tee /dev/stderr | awk -F ' [|] ' -v borda="$BORDA" -v quantas="$1" '
    { split($3, p, /[, x]/); n++; x[n] = p[1]; y[n] = p[2]; l[n] = p[3]; a[n] = p[4]; if (p[1] + 0 < borda) na1++; else na2++ }
    END {
      for (i = 1; i < n; i++) for (j = i + 1; j <= n; j++)
        if (x[i] + 8 < x[j] + l[j] && x[j] + 8 < x[i] + l[i] && y[i] + 8 < y[j] + a[j] && y[j] + 8 < y[i] + a[i]) cobertas++
      print n + 0 " janelas: " na1 + 0 " na primeira tela, " na2 + 0 " na segunda; " cobertas + 0 " cobertas"
      exit !(n == quantas && na1 && na2 && !cobertas)
    }'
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
