renovar 2>&1 | tail -3
CO="control down, option down"
curto() { sed 's/t2_tirm_tra_dark-fluid/FLAIR/; s/Ax T2 FLAIR FS/ANTERIOR/; s/ep2d_diff_3scan_trace_p2_//; s/t1_mprage_sag_p2_iso/T1/; s/t2_tse_tra_512/T2/; s/SWI_Images/SWI/; s/ ([0-9]*)//; s/| camada 0 | //'; }
janelas() { rato janelas | grep "camada 0" | grep -v "^ |" | cut -c1-110 | curto; }
ordem() { rato janelas | grep "camada 0" | grep -v "^ |" | cut -d'|' -f1 | curto | tr '\n' ' '; }
echo "== fecha a SWI, vai à FLAIR, conclui e volta"; abrir PL03261229 6; sleep 4; ordem; echo
A="$(rato janelas | grep "^SWI" | head -1 | cut -d'|' -f3)"; X=$(echo $A | sed 's/,.*//'); Y=$(echo $A | sed 's/.*,\([0-9]*\) .*/\1/'); rato clique @$((X+150)),$((Y+250)); sleep 1; sete 13 "command down"; sleep 3
rato clique @300,500; sleep 4; ordem; echo
teclar n; teclar x; sleep 3; echo "$(imagens) janelas"; [ "$(imagens)" = 0 ] || { teclar n; teclar x; sleep 3; echo "$(imagens) janelas"; }
sete 6 "$CO"; for i in $(seq 1 12); do sleep 1; [ "$(imagens)" -gt 5 ] && break; done; sleep 3; janelas
echo "== com o texto na frente, ⌃⌥P"; open -a TextEdit "$RUNNER_TEMP/laudo.txt"; sleep 2; sete 35 "$CO"; for i in $(seq 1 14); do sleep 1; ordem; echo; done
echo "== ⌃⌥Z"; sete 6 "$CO"; sleep 12; ordem; echo
osascript -e 'tell application "System Events" to get name of first process whose frontmost is true'
diario 2m | grep -a "comando\|não deu\|volta\|protocolo" | tail -14
