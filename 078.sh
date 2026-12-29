# Rede lenta: o exame atual e depois o anterior, trazidos por link do PACS de teste.
source "$RUNNER_TEMP/passos/compilar.sh"; renovar
agora() { python3 -c "import datetime; print(datetime.datetime.now().strftime('%H:%M:%S.%f')[:-3], end=' ')"; }
diario() { log show --last ${1:-1m} --style compact --predicate 'subsystem == "app.neurolaudo.isixplugin"' 2>/dev/null | cut -c12-24,81-230 | tail -${2:-8}; }
# Conta as séries numeradas (2 a 8) do exame de encéfalo à mostra.
conta() { for i in $(seq 1 $1); do sleep 0.4; agora; echo "$(rato janelas | grep -c '([2-8]).*camada 0') janelas"; done; }

rm -rf "$RUNNER_TEMP/pacs"; python "$RAIZ/engine/scripts/make_phantom.py" --rm "$RUNNER_TEMP/pacs" >/dev/null 2>&1
pkill -f fake_pacs.py; sleep 0.5
nohup python "$RUNNER_TEMP/passos/fake_pacs.py" "$RUNNER_TEMP/pacs" --ae PACSFALSO --porta 11112 --pausa 0.2 --destino ISIXTESTE=127.0.0.1:11113 > "$RUNNER_TEMP/pacs.txt" 2>&1 &
sleep 4
uid() { python -c "import glob, pydicom; print(pydicom.dcmread(sorted(glob.glob('$RUNNER_TEMP/pacs/$1/01/*.dcm'))[0]).StudyInstanceUID)"; }
link() { open "osirix://?methodName='Retrieve'&retrieveOnlyIfNeeded='yes'&ServerName='PACSFALSO'&filterKey='StudyInstanceUID'&filterValue='$(uid $1)'&then=Open"; }
t0=$(date +%s); agora; link atual
for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16; do sleep 2; echo "$(( $(date +%s) - t0 )) s: $(imagens) janelas"; case $i in 2|8|13|16) foto d$i;; esac; done
tail -1 "$RUNNER_TEMP/pacs.txt"; diario 2m 14
