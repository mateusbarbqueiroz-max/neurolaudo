curl -fsSL https://raw.githubusercontent.com/mateusbarbqueiroz-max/neurolaudo/mesa-codigo/engine/scripts/make_worklist.py -o "$RAIZ/engine/scripts/make_worklist.py"
df -h / | tail -1; sysctl -n hw.memsize hw.ncpu
time python "$RAIZ/engine/scripts/make_worklist.py" "$RUNNER_TEMP/grande" rm-grande angio-tc-grande angio-tc-grande-anterior
du -sh "$RUNNER_TEMP/grande"/*
