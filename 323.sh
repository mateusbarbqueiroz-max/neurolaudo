source "$RUNNER_TEMP/reais.sh"
fechar
for e in cervical-siemens-2 cervical-ge-2 lombar-philips-2 toracica-philips-2; do echo "# $e"; banco $e; done
abre cervical-siemens-2; tecnica; par 1
fechar; abre cervical-ge-2; tecnica; par 1
memoria
