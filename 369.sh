ordem() { rato janelas | grep "camada 0" | grep -v "^ |" | cut -d'|' -f1 | sed 's/t2_tirm_tra_dark-fluid/FLAIR/; s/Ax T2 FLAIR FS/ANTERIOR/; s/ep2d_diff_3scan_trace_p2_//; s/t1_mprage_sag_p2_iso/T1/; s/t2_tse_tra_512/T2/; s/SWI_Images/SWI/; s/([0-9]*) *//; s/ *$//' | tr '\n' ' '; }
ativa() { /usr/bin/osascript -e 'tell application "System Events" to tell process "IsiX DICOM Viewer" to get name of (value of attribute "AXFocusedWindow")' 2>&1 | cut -c1-60; }
na_frente() { /usr/bin/osascript -e 'tell application "System Events" to get name of first process whose frontmost is true' 2>&1; }
echo "frente: $(na_frente); ativa: $(ativa)"; ordem; echo
rato clique @2200,300; sleep 1; echo "1 clique no FLAIR: $(ordem) / ativa: $(ativa)"
fotos clique
rato clique @2200,400; sleep 1; echo "2 cliques: $(ordem) / ativa: $(ativa)"
rato clique @3000,400; sleep 1; echo "clique no TRACEW ou ADC: $(ordem) / ativa: $(ativa)"
rato clique @2200,400; sleep 1; echo "FLAIR de novo: $(ordem) / ativa: $(ativa)"
rato janelas | cut -c1-120 | head -30
