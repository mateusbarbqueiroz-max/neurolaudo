cat > "$RUNNER_TEMP/telas.scpt.txt" <<'EOF'
tell application "System Events"
  set saida to ""
  repeat with p in (every process whose background only is false)
    try
      repeat with w in windows of p
        set saida to saida & (name of p) & " | " & (name of w as text) & linefeed
        try
          repeat with t in (static texts of w)
            set saida to saida & "    " & (value of t as text) & linefeed
          end repeat
          repeat with b in (buttons of w)
            set saida to saida & "    [" & (name of b as text) & "]" & linefeed
          end repeat
        end try
      end repeat
    end try
  end repeat
  return saida
end tell
EOF
telas() { osascript "$RUNNER_TEMP/telas.scpt.txt" 2>/dev/null | grep -v '^    \[missing\|^ *$'; }
ID=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/Info.plist")
SQL="$(find "$BANCO" -name Database.sql | head -1)"; q() { sqlite3 "$SQL" "$1"; }
abrir PL01261229 3; sleep 4; rato clique @500,350; sleep 1; teclar l; sleep 1; rato linha "@450,350,650,350"; sleep 2; fechar; sleep 3
frente; teclar q "command down"; for i in $(seq 1 40); do pgrep -f "$PROCESSO" >/dev/null || break; sleep 0.5; done; pgrep -fl "$PROCESSO" || echo "IsiX fechado"
A=$(($(date +%s) - 978307200))
q "update ZSTUDY set ZDATEADDED = $A - 20 * 86400 where ZACCESSIONNUMBER <> 'PL09261229'"
q "update ZSTUDY set ZDATEOPENED = $A - 3 * 86400 where ZACCESSIONNUMBER = 'PL03261229'"
q "update ZSTUDY set ZDATEOPENED = $A - 16 * 86400 where ZACCESSIONNUMBER = 'PL01261229'"; q "update ZSERIES set ZDATEOPENED = $A - 16 * 86400 where ZDATEOPENED is not null"
L=$(q "select Z_PK from ZALBUM where ZNAME='Casos interessantes' or ZNAME='Interesting Cases'"); q "insert into Z_1STUDIES values ($L, (select Z_PK from ZSTUDY where ZACCESSIONNUMBER='PL08261229'))"; q 'pragma wal_checkpoint(TRUNCATE)' >/dev/null
q 'select ZACCESSIONNUMBER, datetime(ZDATEADDED+978307200,"unixepoch"), datetime(ZDATEOPENED+978307200,"unixepoch"), (select count(*) from Z_1STUDIES where Z_5STUDIES=ZSTUDY.Z_PK) from ZSTUDY order by 1'
for k in DATABASELOCATION DEFAULT_DATABASELOCATION; do defaults write "$ID" $k -int 1; done; for k in DATABASELOCATIONURL DEFAULT_DATABASELOCATIONURL; do defaults write "$ID" $k -string "$BANCO"; done; defaults write "$ID" LinkSchemeSupport -bool YES
defaults write "$ID" AUTOCLEANINGDATE -bool YES; defaults write "$ID" AUTOCLEANINGDATEOPENED -bool YES; defaults write "$ID" AUTOCLEANINGDATEOPENEDDAYS -int 14; defaults write "$ID" dontDeleteStudiesWithComments -bool NO; defaults write "$ID" AUTOCLEANINGSPACESIZE -int -10
open -a "$APP" --args -AppleLanguages '(pt-BR)' -AppleLocale pt_BR -CheckHorosUpdates NO -moveToApplicationsFolderAlertSuppress YES; for i in $(seq 1 30); do rato janelas | grep -q " DB |" && break; sleep 1; done; sleep 6; permitir
echo "aberto às $(date +%T)"; ps -o lstart= -p "$(pgrep -f "$PROCESSO" | head -1)"
