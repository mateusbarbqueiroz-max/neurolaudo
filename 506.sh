BORDA=1920; CO="control down, option down"; SAIDA="$PWD"; ID=thalesmms.isis.workstation
# Como o IsiX vem de fábrica: a lista em um monitor, as imagens no outro. O laudo e a página do PACS (dois textos, lado a lado) ficam por
# cima da lista, e o IsiX a punha na frente dos dois a cada exame que chegava e a cada clique em uma imagem.
na_mesa() {
  echo "Página do PACS" > "$RUNNER_TEMP/pacs.txt"; open -a TextEdit "$RUNNER_TEMP/pacs.txt"; sleep 2
  osascript - $((BORDA / 2)) <<'EOF'
on run argv
  set meia to (item 1 of argv) as integer
  tell application "System Events" to tell process "TextEdit"
    set position of window "laudo.txt" to {0, 31}
    set size of window "laudo.txt" to {meia, 600}
    set position of window "pacs.txt" to {meia, 31}
    set size of window "pacs.txt" to {meia, 600}
  end tell
end run
EOF
}
laudo() {
  osascript -e 'tell application "System Events" to tell process "TextEdit"' -e 'set frontmost to true' \
    -e 'perform action "AXRaise" of window "pacs.txt"' -e 'perform action "AXRaise" of window "laudo.txt"' -e 'end tell' >/dev/null
  sleep 1.5
}
textos_a_vista() {
  local a b; a="$(rato avista TextEdit laudo)"; b="$(rato avista TextEdit pacs)"; echo "laudo: $a; PACS: $b"
  [[ "$a" == "100 %"* && "$b" == "100 %"* ]]
}
lista_a_vista() { local a; a="$(rato avista "IsiX DICOM Viewer" "$(basename "$BANCO")")"; echo "lista: $a"; [[ "$a" == "100 %"* ]]; }
na_tela_das_imagens() {
  local l; l="$(rato janelas | grep "^$1 |" | head -1)"; echo "${l:-sem a janela $1}"
  awk -F ' [|] ' -v borda="$BORDA" '{ split($3, p, ","); exit !(NF == 3 && p[1] + 0 >= borda) }' <<< "$l"
}
fechar; na_mesa; laudo
abrir PL03261229 6; sleep 4
fotos f2-laudo || echo "captura falhou"
conferir "laudo em um monitor: o exame que chega não o cobre com a lista" textos_a_vista
laudo; rato clique "$(na_imagem t2_tirm 64 64)"; sleep 2.5
conferir "laudo em um monitor: o clique em uma imagem não o cobre" textos_a_vista
laudo; frente; sleep 2
conferir "laudo em um monitor: pelo Dock, a lista de exames aparece" lista_a_vista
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
defaults read $ID NeuroLaudoLugares
echo "painel fixo:"; laudo; sete 45 "$CO"; sleep 3; rato janelas | grep "^NeuroLaudo |"; lugares; fechar_isix; abrir_isix; sleep 3; abrir PL03261229 6; sleep 3; echo "depois de reabrir o IsiX:"; rato janelas | grep "^NeuroLaudo |"; lugares; fotos f2-painel; laudo; sete 45 "$CO"; sleep 2
