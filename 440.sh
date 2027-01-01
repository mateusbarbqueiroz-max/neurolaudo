telas() { osascript "$RUNNER_TEMP/telas.scpt.txt" | grep -v '^    \[missing\|^ *$'; }
ID=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/Info.plist")
B=~/"Exames/IsiX Data/Database.sql"; q() { sqlite3 "$B" "$1"; }
fechar; sleep 2; frente; teclar q "command down"; for i in $(seq 1 40); do pgrep -f "$PROCESSO" >/dev/null || break; sleep 0.5; done; pgrep -fl "$PROCESSO" || echo "IsiX fechado"
q 'select ZACCESSIONNUMBER, datetime(ZDATEADDED+978307200,"unixepoch"), ZSTATETEXT, ZCOMMENT from ZSTUDY'
find ~/Exames -iname "*roi*" | head -5; find ~/"Exames/IsiX Data" -type d -maxdepth 2 | sed "s|$HOME||" | head -20; du -sh ~/"Exames/IsiX Data"
q 'update ZSTUDY set ZDATEADDED = ZDATEADDED - 864000, ZDATEOPENED = ZDATEOPENED - 864000'; q 'pragma wal_checkpoint(TRUNCATE)'
q 'select ZACCESSIONNUMBER, datetime(ZDATEADDED+978307200,"unixepoch") from ZSTUDY'
defaults write "$ID" AUTOCLEANINGSPACESIZE -string "-50"; df -h ~ | tail -1
open "/Applications/IsiX DICOM Viewer.app"; for i in $(seq 1 40); do telas | grep -q "Exames DB" && break; sleep 2; done; sleep 8
for m in Arquivo Rede Editar; do echo "-- $m"; osascript -e "tell application \"System Events\" to tell process \"IsiX DICOM Viewer\" to get name of every menu item of menu 1 of menu bar item \"$m\" of menu bar 1" | tr ',' '\n' | grep -i "limpeza\|banco\|apag\|exclu"; done; telas | head -20; foto antes
