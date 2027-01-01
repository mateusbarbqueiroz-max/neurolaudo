python -m pip install --quiet pillow 2>&1 | grep -v notice | tail -1
SAIDA="$PWD"; CO="control down, option down"; pkill -x tela; sleep 2; BORDA=$(rato telas | sed -n 's/^tela .*: 0,0 \([0-9]*\)x.*principal.*/\1/p' | head -1)
ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/Info.plist")"; defaults write "$ID" NeuroLaudoTeclasNoLaudo -bool YES
echo "Laudo de teste" > "$RUNNER_TEMP/laudo.txt"; python "$RAIZ/engine/scripts/make_worklist.py" "$RUNNER_TEMP/retina" rm-lombar-curva | tail -1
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
sleep 14
fechar
abrir PL13261229 3; sleep 3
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
cat conferencias.txt
