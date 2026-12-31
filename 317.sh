source "$RUNNER_TEMP/reais.sh"
frente; fechar; marca
t=$SECONDS; open -a "$APP" "$RUNNER_TEMP/publicos"/*/; sleep 8; clicar_isix "Copiar links"
B=$(find "$BANCO" -name "Database.sql" | head -1); echo "banco: $B"
for i in $(seq 1 60); do
  n=$(sqlite3 "file:$B?mode=ro" "select count(*) from ZSTUDY" 2>/dev/null); m=$(sqlite3 "file:$B?mode=ro" "select sum(ZNUMBEROFIMAGES) from ZSERIES" 2>/dev/null); [ "$m" = "$ant" ] && [ "${n:-0}" -ge 20 ] && break; ant=$m; sleep 5
done
echo "$n exames, $m imagens no banco em $((SECONDS - t)) s"; clicar_isix "Copiar links"; permitir
telas; novas 10; memoria
