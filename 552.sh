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

aviso() { rato janelas | grep -i "camada" | grep -v "camada 0 " | head -6; }
frente; sleep 1; fechar; frente; sleep 2
echo "== duplo clique na miniatura da SWI"
rato duplo "@663,630"; for i in $(seq 1 30); do [ "$(imagens)" = 7 ] && break; sleep 0.5; done; sleep 3
echo "$(imagens) imagens; na frente: $(foco); primeira: $(rato janelas | grep "| camada 0 |" | grep -v "^ |\|banco" | head -1 | cut -d'|' -f1)"; esta_ativa SWI
fechar; frente; sleep 2
echo "== reaberto pelo link, sem escolher nada"
open "isix://?methodName=DisplayStudy&AccessionNumber=PL03261229"; for i in $(seq 1 30); do [ "$(imagens)" = 7 ] && break; sleep 0.5; done; sleep 3; esta_ativa t2_tirm
echo "== U a partir do T1 com contraste"
c="$(janela t1_mprage_sag_p2_iso_GD)"; echo "$c"; set -- $c; rato clique "@$(($1 + $3 / 2)),$(($2 + $4 - 80))"; sleep 1.5; esta_ativa t1_mprage_sag_p2_iso_GD
sete 32 "$CO"; sleep 2; fotos u-gd; sleep 5; echo "par: $(janela t1_mprage_sag_p2_iso_GD) | $(janela "Sag T1 FLAIR")"; fotos u-gd-depois
echo "== U a partir de uma série sem nada parecido no anterior (nenhuma neste exame); de volta"
sete 32 "$CO"; sleep 4; echo "$(imagens) imagens"; esta_ativa t1_mprage_sag_p2_iso_GD
fechar
log show --last 5m --style compact --predicate 'subsystem == "app.neurolaudo.isixplugin"' 2>/dev/null | grep -v "^Timestamp" | sed 's/^[0-9-]* \([0-9:.]*\).*isixplugin[^ ]* */\1  /' | grep -v "ativado" | tail -60

FIMDOIS
bash "$RAIZ/mac/teste/p2.sh" 2>&1 | grep -v "^0$"
