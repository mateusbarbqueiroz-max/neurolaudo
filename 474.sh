telas() { osascript "$RUNNER_TEMP/telas.scpt.txt" 2>/dev/null | grep -v '^    \[missing\|^ *$'; }
q() { sqlite3 "$(find "$BANCO" -name Database.sql | head -1)" "$1"; }
date; ps -o lstart= -p "$(pgrep -f "$PROCESSO" | head -1)"; q 'select ZACCESSIONNUMBER, datetime(ZDATEADDED+978307200,"unixepoch"), datetime(ZDATEOPENED+978307200,"unixepoch"), (select count(*) from Z_1STUDIES where Z_5STUDIES=ZSTUDY.Z_PK) from ZSTUDY order by 1'
rato janelas | cut -c1-110 | head; telas | head -14; foto limpeza; clicar_isix "OK"; sleep 2; rato janelas | cut -c1-110 | head -5
