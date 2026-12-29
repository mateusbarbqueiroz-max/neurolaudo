# Rede lenta: o exame atual e depois o anterior, trazidos por link do PACS de teste.
source "$RUNNER_TEMP/passos/compilar.sh"; frente; fechar
rm -rf "$RUNNER_TEMP/pacs"; python "$RAIZ/engine/scripts/make_phantom.py" --rm "$RUNNER_TEMP/pacs" >/dev/null 2>&1
pkill -f fake_pacs.py; sleep 0.5
nohup python "$RUNNER_TEMP/passos/fake_pacs.py" "$RUNNER_TEMP/pacs" --ae PACSFALSO --porta 11112 --pausa 0.2 --destino ISIXTESTE=127.0.0.1:11113 > "$RUNNER_TEMP/pacs.txt" 2>&1 &
sleep 4
uid() { python -c "import glob, pydicom; print(pydicom.dcmread(sorted(glob.glob('$RUNNER_TEMP/pacs/$1/01/*.dcm'))[0]).StudyInstanceUID)"; }
link() { open "osirix://?methodName='Retrieve'&retrieveOnlyIfNeeded='yes'&ServerName='PACSFALSO'&filterKey='StudyInstanceUID'&filterValue='$(uid $1)'&then=Open"; }
t0=$(date +%s); link atual
for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21; do sleep 2; echo "$(( $(date +%s) - t0 )) s: $(imagens) janelas"; case $i in 3|8|15|20) foto d$i;; esac; done
cat "$RUNNER_TEMP/pacs.txt" | tail -5; registro 1m | tail -12
