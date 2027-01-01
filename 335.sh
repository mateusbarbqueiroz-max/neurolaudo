source "$RUNNER_TEMP/reais.sh"
fechar; abre tc-cranio-ge; marca; ok=0
for i in $(seq 1 12); do
  frente; pbcopy < /dev/null; teclar t "control down, option down"; n=0
  while [ $n -lt 20 ] && [ "$(pbpaste | wc -c | tr -d ' ')" = 0 ]; do sleep 0.25; n=$((n + 1)); done
  [ "$(pbpaste | wc -c | tr -d ' ')" = 0 ] && echo "toque $i: nada em 5 s; na frente: $(osascript -e 'tell application "System Events" to name of first process whose frontmost is true')" || { ok=$((ok + 1)); printf '%s ' "$n"; }
  sleep $((i % 3))
done; echo; echo "$ok de 12 toques"; novas 30 | grep -c "comando tecnica"
