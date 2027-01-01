source "$RUNNER_TEMP/reais.sh"
for e in cervical-ge-2 lombar-hitachi encefalo-ge-4 toracica-philips-2 tc-cranio-toshiba-1-3 cervical-siemens-1 lombar-philips-2 encefalo-ge-2 lombar-toshiba cabeca-pescoco-philips; do
  [ $SECONDS -gt 380 ] && { echo "== $e: sem tempo"; continue; }
  fechar > /dev/null; abre $e > "$RUNNER_TEMP/abre.txt" 2>&1; head -1 "$RUNNER_TEMP/abre.txt"; cortes | grep -v '^$'
done
memoria
