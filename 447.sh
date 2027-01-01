telas() { osascript "$RUNNER_TEMP/telas.scpt.txt" | grep -v '^    \[missing\|^ *$'; }
ID=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/Info.plist")
B=~/"Exames/IsiX Data/Database.sql"; q() { sqlite3 "$B" "$1"; }
q 'update ZSTUDY set ZDATEADDED = ZDATEADDED - 864000, ZDATEOPENED = ZDATEOPENED - 864000'; q 'pragma wal_checkpoint(TRUNCATE)'
defaults write "$ID" AUTOCLEANINGSPACESIZE -string "-50"
open "/Applications/IsiX DICOM Viewer.app"; for i in $(seq 1 40); do telas | grep -q "Exames DB" && break; sleep 2; done; sleep 8
frente; rato linha @346,175,90,142; sleep 3; foto album; echo "em álbum: $(q 'select ZACCESSIONNUMBER, ZALBUM.ZNAME from Z_1STUDIES join ZSTUDY on ZSTUDY.Z_PK=Z_5STUDIES join ZALBUM on ZALBUM.Z_PK=Z_1ALBUMS')"; telas | head -8
echo "antes: $(q 'select group_concat(ZACCESSIONNUMBER) from ZSTUDY')"
open -a "$APP" "$EXAMES/rm-hipofise"; sleep 3; clicar_isix "Copiar arquivos"
for i in 1 2 3 4 5 6; do sleep 3; echo "-- $((i * 3)) s: $(q 'select group_concat(ZACCESSIONNUMBER) from ZSTUDY') | $(imagens)"; done; telas | head -8; rato janelas | grep -v "Terminal\|Finder" | cut -c1-110 | head -14; foto comAviso
