renovar 2>&1 | tail -3
segue() { local antes="" p; for i in $(seq 1 $1); do p="$(rato janelas | grep "camada 0" | grep -v "^ |" | head -1 | cut -d'|' -f1)"; [ "$p" = "$antes" ] || { echo "$(python3 -c 'import time; print("%.2f" % time.time())') $p"; antes="$p"; }; sleep 0.12; done; }
: > /tmp/chave.txt; (abrir PL03261229 6 > /dev/null 2>&1 &); segue 120
echo "== quem tornou ativa cada janela, ao abrir"; grep -n "^###" /tmp/chave.txt; cp /tmp/chave.txt chave-abrir.txt
rato clique @300,400; segue 6; : > /tmp/chave.txt; teclar u; segue 70
echo "== quem tornou ativa cada janela, no U"; grep -n "^###" /tmp/chave.txt; cp /tmp/chave.txt chave-u.txt
