source "$RUNNER_TEMP/reais.sh"
for e in encefalo-ge-4 encefalo-philips-1 tc-toshiba-2 lombar-hitachi encefalo-ge-3 tc-ge lombar-toshiba; do
  [ -n "$(uid $e)" ] || { echo "== $e: sem exame"; continue; }
  fechar > /dev/null; abre $e | head -1; cortes
done
