source "$RUNNER_TEMP/passos/compilar.sh"; renovar
for par in 233:encefalo 290:lombar 271:hipofise 309:cranio 195:avc; do y=${par%%:*}; n=${par##*:}; exame $y; sleep 2; foto $n; fechar_tudo >/dev/null; sleep 1.2; done
registro 2m | tail -12
