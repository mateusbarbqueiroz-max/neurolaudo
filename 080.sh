source "$RUNNER_TEMP/passos/compilar.sh"; frente
agora() { python3 -c "import datetime; print(datetime.datetime.now().strftime('%H:%M:%S.%f')[:-3], end=' ')"; }
diario() { log show --last ${1:-1m} --style compact --predicate 'subsystem == "app.neurolaudo.isixplugin"' 2>/dev/null | cut -c12-24,81-230 | tail -${2:-8}; }
# Conta as séries numeradas (2 a 8) do exame de encéfalo à mostra.
conta() { for i in $(seq 1 $1); do sleep 0.4; agora; echo "$(rato janelas | grep -c '([2-8]).*camada 0') janelas"; done; }

uid() { python -c "import glob, pydicom; print(pydicom.dcmread(sorted(glob.glob('$RUNNER_TEMP/pacs/$1/01/*.dcm'))[0]).StudyInstanceUID)"; }
link() { open "osirix://?methodName='Retrieve'&retrieveOnlyIfNeeded='yes'&ServerName='PACSFALSO'&filterKey='StudyInstanceUID'&filterValue='$(uid $1)'&then=Open"; }
meio 344 348 5; foto e0
t0=$(date +%s); agora; link anterior
for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15; do sleep 2; echo "$(( $(date +%s) - t0 )) s: $(imagens) janelas"; case $i in 2|5|9|15) foto e$i;; esac; done
teclar u; sleep 7; foto e30
diario 1m 14; rato janelas | grep 'camada 0' | grep -v ' 1920x' | head -12
