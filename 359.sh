primeira() { rato janelas | grep "camada 0" | grep -v "^ |" | head -1 | cut -d'|' -f1; }
segue() { local antes="" p; for i in $(seq 1 $1); do p="$(primeira)"; [ "$p" = "$antes" ] || { echo "$(agora) $p"; antes="$p"; }; sleep 0.12; done; }
frente
echo "== U sai"; teclar u; segue 30
echo "== clique na FLAIR, e G (só um aviso)"; rato clique @300,400; segue 6; teclar g; segue 30
echo "== clique na FLAIR, e seta"; rato clique @300,400; segue 6; rato tecla 124; segue 12
echo "== clique na FLAIR, e T"; rato clique @300,400; segue 6; teclar t; segue 30
echo "== clique na FLAIR, e menu Lado a lado"; rato clique @300,400; segue 6; lado_a_lado; segue 30
