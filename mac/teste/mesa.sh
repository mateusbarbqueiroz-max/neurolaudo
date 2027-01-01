#!/bin/bash
# Manda um passo à sessão de Mac aberta por .github/workflows/mesa.yml e mostra o que ele escreveu. Roda na nuvem:
#   gh workflow run mesa.yml --ref main                       abre a sessão (uns 7 minutos até o primeiro passo)
#   [CODIGO=1] [LIMITE=100] bash mac/teste/mesa.sh <<'P' … P  um passo, com os comandos de ui.sh e passos.sh
#   bash mac/teste/mesa.sh <<< 'touch "$RUNNER_TEMP/passos/fim"'   encerra a sessão
# CODIGO=1 manda junto o complemento como está em plugin/; o passo começa com «renovar», que compila e reabre o IsiX.
# A saída e as capturas (foto nome) ficam em $MESA/saida/NNN; MESA é /tmp/mesa se não for dado.
REPO=mateusbarbqueiroz-max/neurolaudo; MESA="${MESA:-/tmp/mesa}"; RAIZ="$(cd "$(dirname "$0")/../.." && pwd)"
mkdir -p "$MESA/saida"
# Um passo mandado antes de a sessão abrir seria tomado por um de sessões anteriores e nunca rodaria.
ID=$(gh api "repos/$REPO/actions/workflows/mesa.yml/runs?per_page=1" --jq '.workflow_runs[0] | select(.status != "completed") | .id')
[ -n "$ID" ] || { echo "Nenhuma sessão aberta: gh workflow run mesa.yml --ref main"; exit 1; }
for t in $(seq 1 200); do
  curl -sfL -r 0-0 -o /dev/null "https://github.com/$REPO/releases/download/mesa/inicio-$ID.zip" && break
  [ "$t" = 200 ] && { echo "a sessão $ID não abriu em 10 minutos"; exit 1; }; sleep 3
done
if [ ! -d "$MESA/ramo/.git" ]; then
  git init -q "$MESA/ramo" && git -C "$MESA/ramo" remote add origin "$(git -C "$RAIZ" remote get-url origin)" || exit 1
  git -C "$MESA/ramo" fetch -q origin refs/heads/mesa 2>/dev/null && git -C "$MESA/ramo" checkout -q -B mesa FETCH_HEAD \
    || git -C "$MESA/ramo" checkout -q --orphan mesa
fi
cd "$MESA/ramo" || exit 1
p=$(printf %03d $(( $(ls [0-9][0-9][0-9].sh 2>/dev/null | wc -l) + 1 )))
if [ -n "$CODIGO" ]; then
  mkdir -p codigo; for d in NeuroLaudo Config script; do rm -rf "codigo/$d"; cp -a "$RAIZ/plugin/$d" codigo/; done
fi
cat > "$p.sh"; bash -n "$p.sh" || { rm "$p.sh"; exit 1; }
git add -A && git -c user.name=Claude -c user.email=noreply@anthropic.com commit -qm "passo $p" \
  && git push -q origin HEAD:refs/heads/mesa || exit 1
for t in $(seq 1 $(( ${LIMITE:-100} / 3 ))); do
  if curl -sfL -o "$MESA/saida/$p.zip" "https://github.com/$REPO/releases/download/mesa/$p.zip"; then
    unzip -qo "$MESA/saida/$p.zip" -d "$MESA/saida/$p"; echo "== passo $p"; cat "$MESA/saida/$p/saida.txt"; ls "$MESA/saida/$p"; exit 0
  fi
  sleep 3
done
echo "passo $p sem resposta em ${LIMITE:-100} s; a saída pode chegar depois em releases/download/mesa/$p.zip"
