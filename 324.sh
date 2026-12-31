source "$RUNNER_TEMP/reais.sh"
fechar
for e in lombar-philips-2 encefalo-philips-1 tc-cranio-toshiba-2 tc-cranio-ge; do echo "# $e"; banco $e; done
abre lombar-philips-2; tecnica; par 1
fechar; abre toracica-philips-2; tecnica; par 0
memoria
