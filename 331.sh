source "$RUNNER_TEMP/reais.sh"
for e in cervical-ge-1 cervical-ge-2; do echo "# $e"; banco $e; done
fechar; abre cervical-ge-2; novas 8; tecnica; par 1
fechar; abre encefalo-hitachi; novas 8; tecnica
fechar; abre cervical-ge-1; novas 8; tecnica
memoria
