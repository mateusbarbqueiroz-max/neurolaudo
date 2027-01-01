fechar_isix; abrir_isix; permitir; q() { sqlite3 "$(find "$BANCO" -name Database.sql | head -1)" "$1"; }
open -a "$APP" "$RUNNER_TEMP/j2k"; for i in $(seq 1 20); do sleep 2; clicar_isix "Copiar arquivos" | grep -q clicado && { echo "copiar: clicado"; break; }; done
for i in $(seq 1 60); do [ "$(q "select count(*) from ZSTUDY where ZACCESSIONNUMBER like 'PL14%'")" = 2 ] && break; sleep 2; done; sleep 20
q 'select ZACCESSIONNUMBER, ZNAME, ZNUMBEROFIMAGES from ZSTUDY order by 1'
