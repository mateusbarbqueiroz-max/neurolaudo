source "$RUNNER_TEMP/reais.sh"
for e in encefalo-philips-1 lombar-philips-1 tc-cranio-toshiba-2 encefalo-hitachi cervical-ge-1 tc-cranio-ge encefalo-ge-3 toracica-philips-1 encefalo-philips-2-1; do
  [ $SECONDS -gt 375 ] && { echo "== $e: sem tempo"; continue; }
  fechar > /dev/null; abre $e > "$RUNNER_TEMP/abre.txt" 2>&1; head -1 "$RUNNER_TEMP/abre.txt"; cortes | grep -v '^$'
done
