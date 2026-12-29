source "$RUNNER_TEMP/passos/compilar.sh"
cat "$RUNNER_TEMP/abrir.sh" | head -20; echo "EXAMES=$EXAMES"; ls "$EXAMES" | tr '\n' ' '; echo; PY=$(ls -d "$RAIZ"/.venv/bin/python "$RUNNER_TEMP"/*/bin/python 2>/dev/null | head -1); echo "py=$PY"; which python3; python3 -c "import pydicom,numpy; print('ok')"
rm -rf "$EXAMES.novo"; python3 "$RUNNER_TEMP/passos/make_worklist.py" "$EXAMES.novo" 2>&1 | tail -2; ls "$EXAMES.novo" | wc -l
