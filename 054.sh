source "$RUNNER_TEMP/passos/compilar.sh"; renovar
/usr/bin/osascript -e 'tell application "System Events" to tell process "IsiX DICOM Viewer" to get name of every menu bar item of menu bar 1' | xxd | sed -n 1,20p | cut -c1-80 | grep -i -A1 "plug"
abrir PL06261229 4; sleep 1; teclar d "command down"; sleep 0.8; rato janelas | grep "camada 0" | grep -c 1920x971
rato duplo @700,252; sleep 9; foto s1; teclar j; sleep 4; foto s2
teclar n; sleep 0.2; teclar n; sleep 0.6; foto s3
registro 1m | tail -6
