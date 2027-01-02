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


na_segunda_todas() { lugares | na_segunda; }
laudo_cheio() {
  osascript -e 'tell application "TextEdit" to activate' >/dev/null; sleep 1
  osascript -e 'tell application "System Events" to tell process "TextEdit" to set value of attribute "AXFullScreen" of window "laudo.txt" to true' >/dev/null; sleep 4
  echo "tela cheia: $(osascript -e 'tell application "System Events" to tell process "TextEdit" to get value of attribute "AXFullScreen" of window 1' 2>&1)"
}
# quanto do laudo está à vista a cada meio segundo, e quem está na frente
segue() { local i; for i in $(seq 1 ${1:-8}); do printf '%s ' "$(rato avista TextEdit laudo | cut -d';' -f1)"; sleep 0.4; done; echo "| na frente: $(foco)"; }
ligar() { osascript -e 'tell application "TextEdit" to activate' >/dev/null; sleep 2; }
N="$(basename "$BANCO")"; B="00003456-0000-1234-0000-000100000000"
lista() { echo "$(rato avista "IsiX DICOM Viewer" "$N" | cut -d';' -f1); $(rato janelas | grep "$N" | head -1)"; }
tudo() { echo "  laudo: $(rato avista TextEdit laudo | cut -d';' -f1); imagens: $(imagens), na segunda tela: $(lugares | na_segunda | grep -c .); na frente: $(foco)"; }
chaves() { for k in "$@"; do echo "  $k: $(defaults read "$ID" $k 2>/dev/null | tr -d '\n ')"; done; }

ativa() { /usr/bin/osascript -e 'tell application "System Events" to tell process "IsiX DICOM Viewer" to get name of (value of attribute "AXFocusedWindow")' 2>&1; }
clica_todas() {
  local s p
  lugares | cut -d'|' -f1 | sed 's/ *$//' | while read -r s; do
    p="$(na_imagem "$s" 64 64)"; rato clique "$p" >/dev/null; sleep 0.9; echo "  clique em $s $p: ativa $(ativa)"; sleep 1.4; echo "     depois: $(ativa)"
  done
}

reg() { log show --start "$1" --style compact --predicate 'subsystem == "app.neurolaudo.isixplugin"' 2>/dev/null | grep -v "^Timestamp" | sed 's/^[0-9-]* \([0-9:.]*\).*isixplugin[^ ]* */\1  /' | cut -c1-220 | tail -${2:-30}; }
ordem() { rato janelas | grep "camada 0" | grep -v "^ |" | head -${1:-14} | cut -c1-90; }
fotos() { screencapture -x "$SAIDA/$1-1.jpg" "$SAIDA/$1-2.jpg" 2>/dev/null || true; for q in "$SAIDA/$1-1.jpg" "$SAIDA/$1-2.jpg"; do [ -f "$q" ] && sips -s format jpeg -Z 1280 "$q" --out "$q" >/dev/null 2>&1; done; }

por() { osascript -e "tell application \"System Events\" to tell process \"IsiX DICOM Viewer\"" -e "set w to first window whose name starts with \"$1\"" -e "set position of w to {$2, $3}" -e "set size of w to {$4, $5}" -e "set position of w to {$2, $3}" -e "end tell" 2>&1 | cut -c1-120; }
mprs() { rato janelas | grep "camada 0" | grep "^MPR" | cut -c1-110; }
agora() { date '+%Y-%m-%d %H:%M:%S'; }
segundos() { local i; for i in $(seq 1 $1); do echo "$(date +%T) $(mprs | tr '\n' ';')"; sleep 1; done; }
pkill -x TextEdit; fechar_isix; segunda_tela 2560 1440 >/dev/null
for k in NonViewerScreenIdentities NonViewerScreens ReserveScreenForDB DatabaseScreen DatabaseScreenPlace DBWindowFrame; do defaults delete "$ID" $k 2>/dev/null; done
defaults write "$ID" NeuroLaudoTeclasNoLaudo -bool YES; abrir_isix; sleep 2; frente
echo "Laudo de teste" > "$RUNNER_TEMP/laudo.txt"; open -F -a TextEdit "$RUNNER_TEMP/laudo.txt"; sleep 4; texto laudo.txt 0 31 1900 950; ligar
na_segunda() { awk -F ' [|] ' -v borda="$BORDA" '{ split($3, p, ","); if (p[1] + 0 >= borda) print }'; }
iguais() { local agora; agora="$(lugares)"; echo "$agora"; [ "$agora" = "$1" ]; }
esta_ativa() {
  local nome; nome="$(/usr/bin/osascript -e 'tell application "System Events" to tell process "IsiX DICOM Viewer" to get name of (value of attribute "AXFocusedWindow")' 2>&1)"
  echo "ativa: $nome"; [[ "$nome" == "$1"* ]]
}
primeira() { local nome; nome="$(rato janelas | grep "| camada 0 |" | grep -v "^ |" | head -1)"; echo "na frente: $nome"; [[ "$nome" == "$1"* ]]; }
laudo() {
  osascript -e 'tell application "System Events" to tell process "TextEdit"' -e 'set frontmost to true' \
    -e 'if exists window "pacs.txt" then perform action "AXRaise" of window "pacs.txt"' \
    -e 'perform action "AXRaise" of window "laudo.txt"' -e 'end tell' >/dev/null
  sleep 1.5
}
espera() { local i; for i in $(seq 1 30); do [ -n "$(janela "$1")" ] && break; sleep 0.5; done; sleep 4; }
abrir PL17261229 3; sleep 4; rato clique "$(na_imagem t1_mprage 64 64)"; sleep 1.5; rato mover "$(na_imagem t1_mprage 69 56)"; sleep 0.5; sete 16; sleep 10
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
sem_mpr() { local l; l="$(rato janelas | grep "^MPR: ")"; echo "${l:-nenhum MPR}"; [ -z "$l" ]; }
sete 16; sleep 4; sete 32; espera "Ax T1 BRAVO"; sete 124 "command down"; sleep 8
conferir "outra sequência nos dois exames: o MPR da que saiu não fica por trás" sem_mpr
sete 7 "$CO"; sleep 4
conferir "exame concluído: nenhum MPR dele fica na tela" sem_mpr


FIMDOIS
bash "$RAIZ/mac/teste/p2.sh" 2>&1 | grep -v '^0$'
