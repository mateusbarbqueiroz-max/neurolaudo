# O exame atual vem do PACS de teste; U traz de lá o anterior.
source "$RUNNER_TEMP/passos/compilar.sh"; frente
agora() { python3 -c "import datetime; print(datetime.datetime.now().strftime('%H:%M:%S.%f')[:-3], end=' ')"; }
diario() { log show --last ${1:-1m} --style compact --predicate 'subsystem == "app.neurolaudo.isixplugin"' 2>/dev/null | cut -c12-24,81-230 | tail -${2:-8}; }
fechar
rm -rf "$RUNNER_TEMP/pacs"; python "$RAIZ/engine/scripts/make_phantom.py" --rm "$RUNNER_TEMP/pacs" >/dev/null 2>&1
pkill -f fake_pacs.py; sleep 0.5
nohup python "$RUNNER_TEMP/passos/fake_pacs.py" "$RUNNER_TEMP/pacs" --ae PACSFALSO --porta 11112 --pausa 0.05 --destino ISIXTESTE=127.0.0.1:11113 > "$RUNNER_TEMP/pacs.txt" 2>&1 &
sleep 4
uid() { python -c "import glob, pydicom; print(pydicom.dcmread(sorted(glob.glob('$RUNNER_TEMP/pacs/$1/01/*.dcm'))[0]).StudyInstanceUID)"; }
t0=$(date +%s); open "osirix://?methodName='Retrieve'&retrieveOnlyIfNeeded='yes'&ServerName='PACSFALSO'&filterKey='StudyInstanceUID'&filterValue='$(uid atual)'&then=Open"
b=-1; for i in $(seq 1 14); do sleep 1.5; a=$(imagens); [ "$a" -gt 2 ] && [ "$a" = "$b" ] && break; b=$a; done; echo "atual em $(( $(date +%s) - t0 )) s: $a janelas"; foto u1
frente; agora; teclar u; sleep 0.8; foto u2
for i in $(seq 1 16); do sleep 1.5; a=$(imagens); [ "$a" -le 3 ] && break; done; agora; echo "$a janelas"; sleep 2.5; foto u3
frente; teclar u; sleep 4; foto u4; echo "$(imagens) janelas"
diario 2m 22; grep -c . "$RUNNER_TEMP/pacs.txt"; tail -8 "$RUNNER_TEMP/pacs.txt"
