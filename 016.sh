source "$RUNNER_TEMP/passos/compilar.sh"; compilar 2>&1 | grep -E "error:|warning:|compilado|COMPILOU" | sort | uniq | sed "s|$RAIZ/plugin/NeuroLaudo/Sources/||" | head -60
