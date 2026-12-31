cat > "$RUNNER_TEMP/reais.sh" <<'FIM_FUNCOES'
# Funções para usar o IsiX com exames públicos reais. Só texto: nenhuma captura de tela.
UIDS="$RUNNER_TEMP/uids.tsv"
uid() { awk -F'\t' -v k="$1" '$1==k {print $2}' "$UIDS"; }
# As janelas de imagem na tela: nome da série e lugar.
telas() { rato janelas | awk -F ' [|] ' '$2 == "camada 0" { split($3, p, /[, x]/); if (p[3] >= 140 && p[4] >= 200 && $1 !~ /myWindow| DB$/) print "    [" $1 "] " $3 }' | sort; }
nomes() { telas | sed 's/^ *\[//; s/\] [-0-9, x]*$//' | sort | tr '\n' ';'; }
quantas() { telas | wc -l | tr -d ' '; }
# Espera as janelas pararem de mudar por 4 s seguidos, sem nenhuma ainda carregando (no máximo $1 s).
calma() {
  local a b=x n=0 t0=$SECONDS
  while [ $((SECONDS - t0)) -lt "${1:-60}" ]; do
    sleep 1; a=$(telas); if [ -n "$a" ] && [ "$a" = "$b" ] && ! grep -q "%\]" <<< "$a"; then n=$((n + 1)); [ $n -ge 4 ] && return 0; else n=0; fi; b=$a
  done; echo "    (ainda mudando depois de ${1:-60} s)"
}
# Espera uma linha do registro com este texto, desde a última marca (no máximo $2 s).
ate() { local t0=$SECONDS; while [ $((SECONDS - t0)) -lt "${2:-60}" ]; do novas 40 | grep -qE "$1" && return 0; sleep 1; done; echo "    (não veio: $1)"; return 1; }
abre() {
  local t0=$SECONDS; marca; open "isix://?methodName=DisplayStudy&StudyInstanceUID=$(uid "$1")"
  ate "protocolo |não foi arrumado|recebido aberto" "${2:-60}"; calma 60
  echo "== $1: $(quantas) janelas em $((SECONDS - t0)) s"; telas
}
# As linhas novas do registro do complemento desde a última chamada.
marca() { date '+%Y-%m-%d %H:%M:%S' > "$RUNNER_TEMP/marca"; }
novas() { log show --start "$(cat "$RUNNER_TEMP/marca")" --style compact --predicate 'subsystem == "app.neurolaudo.isixplugin"' 2>/dev/null | grep -v "^Timestamp" | cut -c12-19,81-330 | tail -"${1:-12}" | sed 's/^/    /'; }
# U: com o par na tela, quais séries, o que o complemento diz e o que fica depois de voltar.
par() {
  local antes; antes=$(nomes); marca; frente; teclar u "control down, option down"; ate "comparação: |sem comparação|não deu" 60; calma 60
  echo "-- U: $(quantas) janelas"; telas; novas 6
  [ -n "${1:-}" ] && for i in $(seq 1 "$1"); do marca; sete 124 "command down"; sleep 2; calma 45; echo "-- ⌘→ $i"; telas; novas 4; done
  marca; frente; teclar u "control down, option down"; ate "comando comparar" 30; calma 60
  [ "$(nomes)" = "$antes" ] && echo "-- U de novo: as janelas voltaram iguais" || { echo "-- U de novo: DIFERENTE"; echo "   antes: $antes"; echo "   agora: $(nomes)"; }
  novas 5
}
tecnica() { marca; frente; pbcopy < /dev/null; teclar t "control down, option down"; ate "comando tecnica" 30; sleep 1; echo "-- técnica:"; pbpaste | sed 's/^/    /'; echo; }
memoria() { ps axo rss,comm | awk '/IsiX DICOM Viewer$/ {print "memória do IsiX: " int($1 / 1024) " MB"}'; }
# Como o IsiX dividiu as séries de um exame no banco de dados dele.
banco() {
  local B; B=$(find "$BANCO" -name "Database.sql" | head -1)
  sqlite3 -separator ' ; ' "file:$B?mode=ro" "select s.ZID, s.ZNAME, s.ZSERIESDESCRIPTION, s.ZNUMBEROFIMAGES, s.ZMODALITY from ZSERIES s join ZSTUDY e on s.ZSTUDY = e.Z_PK where e.ZSTUDYINSTANCEUID = '$(uid "$1")' order by 1" 2>&1 | sed 's/^/    /'
}
FIM_FUNCOES
source "$RUNNER_TEMP/reais.sh"
B=$(find "$BANCO" -name "Database.sql" | head -1); sqlite3 "file:$B?mode=ro" "select group_concat(name,' ') from pragma_table_info('ZSERIES')"
fechar; abre encefalo-ge-4; novas 8; banco encefalo-ge-4
tecnica
par 2
memoria
