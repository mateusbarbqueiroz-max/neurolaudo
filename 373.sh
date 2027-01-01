ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/Info.plist")"
curto() { sed 's/t2_tirm_tra_dark-fluid/FLAIR/; s/Ax T2 FLAIR FS/ANTERIOR/; s/ep2d_diff_3scan_trace_p2_//; s/t1_mprage_sag_p2_iso/T1/; s/t2_tse_tra_512/T2/; s/SWI_Images/SWI/; s/ ([0-9]*)//; s/| camada 0 | //'; }
janelas() { rato janelas | grep "camada 0" | grep -v "^ |" | cut -c1-110 | curto; }
pkill -x TextEdit; fechar; fechar_isix; sleep 1
segunda_tela 2560 1440; rato telas | head -4
defaults write "$ID" NonViewerScreenIdentities -dict; defaults write "$ID" NonViewerScreens -array; defaults write "$ID" ReserveScreenForDB -bool NO
abrir_isix; sleep 2
echo "== como vem de fábrica"; abrir PL03261229 6; sleep 4; janelas
echo "== sem a SWI, e N O"; A="$(rato janelas | grep "^SWI" | head -1 | cut -d'|' -f3)"; echo "SWI em $A"
X=$(echo $A | sed 's/,.*//'); Y=$(echo $A | sed 's/.*,\([0-9]*\) .*/\1/'); rato clique @$((X+150)),$((Y+250)); sleep 1; sete 13 "command down"; sleep 3; janelas
teclar n; teclar o; sleep 3
echo "== N X e N Z"; teclar n; teclar x; sleep 3; echo "$(imagens) janelas"; [ "$(imagens)" = 0 ] || { teclar n; teclar x; sleep 3; echo "$(imagens) janelas"; }
sete 6 "control down, option down"; for i in $(seq 1 12); do sleep 1; [ "$(imagens)" -gt 5 ] && break; done; sleep 3; janelas
echo "== de novo, pelo link"; fechar; sleep 1; abrir PL03261229 5; sleep 4; janelas
echo "== N O outra vez: volta à de fábrica"; teclar n; teclar o; sleep 3; fechar; sleep 1; abrir PL03261229 6; sleep 4; janelas
diario 3m | grep -a "comando\|não deu\|arruma\|protocolo" | tail -14
