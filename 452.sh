telas() { osascript "$RUNNER_TEMP/telas.scpt.txt" | grep -v '^    \[missing\|^ *$'; }
ID=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/Info.plist")
B=~/"Exames/IsiX Data/Database.sql"; q() { sqlite3 "$B" "$1"; }
fechar_isix; sleep 1; defaults write "$ID" NeuroLaudoTeclasNoLaudo -bool YES; defaults write "$ID" AUTOCLEANINGSPACESIZE -string "-50"
q 'update ZSTUDY set ZDATEADDED = ZDATEADDED - 864000, ZDATEOPENED = ZDATEOPENED - 864000'; q 'pragma wal_checkpoint(TRUNCATE)'
open "/Applications/IsiX DICOM Viewer.app"; for i in $(seq 1 40); do telas | grep -q "Exames DB" && break; sleep 2; done; sleep 8
echo "antes: $(q 'select group_concat(ZACCESSIONNUMBER) from ZSTUDY')"
open -a "$APP" "$EXAMES/tc-cranio"; sleep 3; clicar_isix "Copiar arquivos"
for i in 1 2 3 4 5; do sleep 4; echo "-- $((i * 4)) s: $(q 'select group_concat(ZACCESSIONNUMBER) from ZSTUDY') | janelas $(imagens)"; done; telas | head -7; registro 2m | tail -6; foto comAviso
open -a TextEdit; sleep 3; sete 40 "control down, option down"; sleep 1; foto tecla; sleep 2
echo "== OK"; clicar_isix "OK"; sleep 1; telas | head -4; for i in 1 2 3 4 5; do sleep 3; echo "-- $((i * 3)) s: janelas $(imagens)"; done; telas | head -5; registro 1m | tail -8; foto depois
rato janelas | grep -v "Terminal\|Finder" | cut -c1-110 | head -12
