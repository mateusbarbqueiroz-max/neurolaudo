telas() { osascript "$RUNNER_TEMP/telas.scpt.txt" 2>/dev/null | grep -v '^    \[missing\|^ *$'; }
SQL="$(find "$BANCO" -name Database.sql | head -1)"; q() { sqlite3 "$SQL" "$1"; }
date; ps -o lstart= -p "$(pgrep -f "$PROCESSO" | head -1)"
q 'select ZACCESSIONNUMBER, datetime(ZDATEADDED+978307200,"unixepoch"), datetime(ZDATEOPENED+978307200,"unixepoch"), (select count(*) from Z_1STUDIES where Z_5STUDIES=ZSTUDY.Z_PK) from ZSTUDY order by 1'
rato janelas | cut -c1-100 | head -8; registro 10m 2>/dev/null | grep -i "clean\|limpeza\|delet" | tail -8 | cut -c1-200; foto agora
