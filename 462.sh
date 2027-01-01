telas() { osascript "$RUNNER_TEMP/telas.scpt.txt" 2>/dev/null | grep -v '^    \[missing\|^ *$'; }
SQL="$(find "$BANCO" -name Database.sql | head -1)"; q() { sqlite3 "$SQL" "$1"; }
osascript -e 'tell application "System Events" to keystroke "w" using command down'; sleep 1
frente; teclar q "command down"; for i in $(seq 1 40); do pgrep -f "$PROCESSO" >/dev/null || break; sleep 0.5; done; pgrep -fl "$PROCESSO" || echo "IsiX fechado"
q "select ZSTUDY.ZACCESSIONNUMBER, count(*), datetime(max(ZSERIES.ZDATEOPENED)+978307200,'unixepoch') from ZSERIES join ZSTUDY on ZSTUDY.Z_PK=ZSERIES.ZSTUDY group by 1"
q "update ZSERIES set ZDATEOPENED = $(($(date +%s) - 978307200 - 16 * 86400)) where ZDATEOPENED is not null and ZSTUDY = (select Z_PK from ZSTUDY where ZACCESSIONNUMBER='PL01261229')"
q "update ZSTUDY set ZDATEOPENED = $(($(date +%s) - 978307200 - 16 * 86400)) where ZACCESSIONNUMBER='PL01261229'"; q 'pragma wal_checkpoint(TRUNCATE)' >/dev/null
open -a "$APP" --args -AppleLanguages '(pt-BR)' -AppleLocale pt_BR -CheckHorosUpdates NO -moveToApplicationsFolderAlertSuppress YES; for i in $(seq 1 30); do rato janelas | grep -q " DB |" && break; sleep 1; done; sleep 6
frente; osascript -e 'tell application "System Events" to tell process "IsiX DICOM Viewer" to click menu item "Visualizar limpeza automática..." of menu 1 of menu item "Arquivos e manutenção" of menu 1 of menu bar item "Arquivo" of menu bar 1' >/dev/null 2>&1; sleep 5; telas | head -4; foto previa; date
