source "$RUNNER_TEMP/reais.sh"
for e in cervical-siemens-2 cervical-ge-2; do echo "# $e"; banco $e; done
fechar; marca; abre cervical-siemens-2; novas 6; tecnica; par 1
fechar; marca; abre cervical-ge-2; novas 6; tecnica; par 1
memoria
