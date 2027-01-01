telas() { osascript "$RUNNER_TEMP/telas.scpt.txt" 2>/dev/null | grep -v '^    \[missing\|^ *$'; }
ID=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/Info.plist")
q() { sqlite3 "$(find "$BANCO" -name Database.sql | head -1)" "$1"; }
ls "$RUNNER_TEMP/telas.scpt.txt" 2>&1 | head -1; exames 2>/dev/null | head -12
q 'select ZACCESSIONNUMBER, ZNAME, datetime(ZDATEADDED+978307200,"unixepoch"), datetime(ZDATEOPENED+978307200,"unixepoch"), ZPATIENTUID is not null from ZSTUDY order by 1'
abrir PL01261229 3; sleep 5; imagens; rato janelas | grep "camada 0" | cut -c1-90 | head -6
