CO="control down, option down"
ordem() { rato janelas | grep "camada 0" | grep -v "^ |" | cut -d'|' -f1 | sed 's/t2_tirm_tra_dark-fluid/FLAIR/; s/Ax T2 FLAIR FS/ANTERIOR/; s/ep2d_diff_3scan_trace_p2_//; s/t1_mprage_sag_p2_iso/T1/; s/t2_tse_tra_512/T2/; s/SWI_Images/SWI/; s/([0-9]*) *//; s/ *$//' | tr '\n' ' '; }
segue() { local antes="" p; for i in $(seq 1 $1); do p="$(ordem)"; [ "$p" = "$antes" ] || { echo "$(agora) $p"; antes="$p"; }; sleep 0.08; done; }
frente; sleep 1; fechar; sleep 1
echo "== abre"; (abrir PL03261229 6 > /dev/null 2>&1 &); segue 100
rato clique @2200,300; sleep 1; echo "clique: $(ordem)"
open -a TextEdit "$RUNNER_TEMP/laudo.txt"; sleep 2; echo "com o texto: $(ordem)"
echo "== U entra"; agora; sete 32 "$CO"; segue 55
echo "== U sai"; agora; sete 32 "$CO"; segue 55
echo "== IsiX na frente de novo"; frente; sleep 2; ordem; echo
diario 2m | grep -a "compar\|protocolo\|volta" | tail -12
