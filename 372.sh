CO="control down, option down"
ordem() { rato janelas | grep "camada 0" | grep -v "^ |" | cut -d'|' -f1 | sed 's/t2_tirm_tra_dark-fluid/FLAIR/; s/Ax T2 FLAIR FS/ANTERIOR/; s/ep2d_diff_3scan_trace_p2_//; s/t1_mprage_sag_p2_iso/T1/; s/t2_tse_tra_512/T2/; s/SWI_Images/SWI/; s/([0-9]*) *//; s/ *$//' | tr '\n' ' '; }
segue() { local antes="" p; for i in $(seq 1 $1); do p="$(ordem)"; [ "$p" = "$antes" ] || { echo "$(agora) $p"; antes="$p"; }; sleep 0.05; done; }
frente; sleep 1; fechar; fechar_isix; pkill -x tela; sleep 3; rm -f "$RUNNER_TEMP/tela.txt"
rato telas
abrir_isix; sleep 2
abrir PL03261229 6; sleep 4; echo "aberto, um monitor: $(ordem)"
open -a TextEdit "$RUNNER_TEMP/laudo.txt"; sleep 2; echo "com o texto: $(ordem)"
echo "== U entra"; agora; sete 32 "$CO"; segue 45
echo "== U sai"; agora; sete 32 "$CO"; segue 45
echo "== U entra"; agora; sete 32 "$CO"; segue 40
echo "== U sai"; agora; sete 32 "$CO"; segue 40
rato janelas | grep "camada 0" | cut -c1-100 | head -14
echo "== X"; sete 7 "$CO"; sleep 3; [ "$(imagens)" -gt 0 ] && { sete 7 "$CO"; sleep 3; }; echo "$(imagens) janelas"
echo "== Z"; sete 6 "$CO"; for i in 1 2 3 4 5 6 7 8 9 10 11 12; do sleep 1; [ "$(imagens)" -gt 6 ] && break; done; sleep 3; echo "$(agora) $(imagens) janelas: $(ordem)"
echo "== U depois do Z"; sete 32 "$CO"; sleep 6; echo "$(ordem)"
osascript -e 'tell application "System Events" to get name of first process whose frontmost is true'
diario 2m | grep -a "comando\|compara\|deu\|volta" | tail -14
