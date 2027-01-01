curto() { sed 's/t2_tirm_tra_dark-fluid/FLAIR/; s/Ax T2 FLAIR FS/ANTERIOR/; s/ep2d_diff_3scan_trace_p2_//; s/t1_mprage_sag_p2_iso/T1/; s/t2_tse_tra_512/T2/; s/SWI_Images/SWI/; s/ ([0-9]*)//; s/| camada 0 | //'; }
janelas() { rato janelas | grep "camada 0" | grep -v "^ |" | cut -c1-110 | curto; }
ordem() { rato janelas | grep "camada 0" | grep -v "^ |" | cut -d'|' -f1 | curto | tr '\n' ' '; }
echo "== agora"; janelas
echo "== ⌃⌥Z com o texto na frente"; agora; sete 6 "control down, option down"; for i in $(seq 1 16); do sleep 0.7; echo "$(agora) $(ordem)"; done | uniq -f1
osascript -e 'tell application "System Events" to get name of first process whose frontmost is true'
diario 1m | tail -6
