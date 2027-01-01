janelas() { rato janelas | grep "camada 0" | grep -v "^ |" | cut -c1-110; }
echo "== agora"; janelas; diario 4m | grep -a -v "nomes\|série chegou" | tail -22
CO="control down, option down"
segue() { local antes="" p; for i in $(seq 1 $1); do p="$(rato janelas | grep "camada 0" | grep -v "^ |" | head -2 | cut -d'|' -f1 | tr '\n' '/')"; [ "$p" = "$antes" ] || { echo "$(agora) $p"; antes="$p"; }; sleep 0.1; done; }
frente; sleep 1; fechar; abrir PL03261229 6; sleep 3; janelas | head -3
open -a TextEdit "$RUNNER_TEMP/laudo.txt"; sleep 2
echo "== U entra"; agora; sete 32 "$CO"; segue 50
echo "== U sai"; agora; sete 32 "$CO"; segue 50
echo "== X e Z"; agora; sete 7 "$CO"; sleep 3; echo "$(imagens) janelas"; agora; sete 6 "$CO"; for i in $(seq 1 14); do sleep 1; echo "$(agora) $(imagens) janelas"; done; janelas
diario 1m | tail -14
