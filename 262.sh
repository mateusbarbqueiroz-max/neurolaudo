fechar; sleep 1
python3 "$GITHUB_WORKSPACE/engine/scripts/make_phantom.py" "$RUNNER_TEMP/fantoma" | tail -1
open -a "$APP" "$RUNNER_TEMP/fantoma"; sleep 12; clicar_isix "Copy Links"; clicar_isix "Copiar Links"; sleep 12
rato janelas | grep "camada 0" | cut -c1-90; foto fantoma
rato clique 0.53,0.53
for i in $(seq 1 32); do rato tecla 124; done
sleep 2; teclar e; sleep 1
rato linha 0.59,0.565,0.60,0.575 0.41,0.565,0.42,0.575; sleep 1
printf "" | pbcopy; teclar g; sleep 2; foto area; pbpaste; echo
diario 1m 3
