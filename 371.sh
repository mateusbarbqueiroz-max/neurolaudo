renovar 2>&1 | tail -3
CO="control down, option down"
ordem() { rato janelas | grep "camada 0" | grep -v "^ |" | cut -d'|' -f1 | sed 's/t2_tirm_tra_dark-fluid/FLAIR/; s/Ax T2 FLAIR FS/ANTERIOR/; s/ep2d_diff_3scan_trace_p2_//; s/t1_mprage_sag_p2_iso/T1/; s/t2_tse_tra_512/T2/; s/SWI_Images/SWI/; s/([0-9]*) *//; s/ *$//' | tr '\n' ' '; }
segue() { local antes="" p; for i in $(seq 1 $1); do p="$(ordem)"; [ "$p" = "$antes" ] || { echo "$(agora) $p"; antes="$p"; }; sleep 0.05; done; }
frente; sleep 1; fechar; abrir PL03261229 6; sleep 4; echo "aberto: $(ordem)"
open -a TextEdit "$RUNNER_TEMP/laudo.txt"; sleep 2; echo "com o texto: $(ordem)"
echo "== U entra"; agora; sete 32 "$CO"; segue 50
echo "== U sai"; agora; sete 32 "$CO"; segue 50
echo "== U entra"; agora; sete 32 "$CO"; segue 40
echo "== U sai"; agora; sete 32 "$CO"; segue 40
echo "== K"; agora; sete 40 "$CO"; segue 40
echo "== K de novo"; agora; sete 40 "$CO"; segue 40
osascript -e 'tell application "System Events" to get name of first process whose frontmost is true'
diario 1m | grep -a "comando\|compara\|deu" | tail -12
