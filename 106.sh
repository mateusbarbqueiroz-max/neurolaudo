# Exame chegando devagar enquanto o usuário já rola as imagens: as janelas não podem mudar sob os olhos dele.
source "$RUNNER_TEMP/passos/compilar.sh"; frente; fechar
pkill -f fake_pacs.py; rm -rf "$RUNNER_TEMP/pacs"; python "$RAIZ/engine/scripts/make_phantom.py" --rm "$RUNNER_TEMP/pacs" >/dev/null 2>&1
python - "$RUNNER_TEMP/pacs" P7003 <<'P'
import pathlib, sys, pydicom
for f in pathlib.Path(sys.argv[1]).rglob("*.dcm"):
    d = pydicom.dcmread(f); d.PatientID = sys.argv[2]; d.PatientName = "FANTOMA^" + sys.argv[2]; d.save_as(f)
P
nohup python "$RUNNER_TEMP/passos/fake_pacs.py" "$RUNNER_TEMP/pacs" --ae PACSFALSO --porta 11112 --pausa 0.3 --destino ISIXTESTE=127.0.0.1:11113 > "$RUNNER_TEMP/pacs.txt" 2>&1 &
sleep 3; U=$(python -c "import glob, pydicom; print(pydicom.dcmread(sorted(glob.glob('$RUNNER_TEMP/pacs/atual/01/*.dcm'))[0]).StudyInstanceUID)")
open "osirix://?methodName='Retrieve'&retrieveOnlyIfNeeded='yes'&ServerName='PACSFALSO'&filterKey='StudyInstanceUID'&filterValue='$U'&then=Open"
for i in $(seq 1 30); do sleep 0.5; [ "$(imagens)" -gt 0 ] && break; done; sleep 3; rato clique @900,600; sleep 0.3
for i in 1 2 3 4 5 6 7 8; do rato tecla 124; sleep 0.08; done; sleep 1; foto r1
for i in $(seq 1 30); do sleep 1; log show --last 40s --style compact --predicate 'subsystem == "app.neurolaudo.isixplugin"' 2>/dev/null | grep -q "exame completo" && break; done; sleep 1.5; foto r2
frente; teclar k; sleep 3.5; foto r3
rato clique @735,45; sleep 1; foto r4; rato clique @735,45; sleep 0.5
log show --last 1m --style compact --predicate 'subsystem == "app.neurolaudo.isixplugin"' 2>/dev/null | cut -c12-24,81-190 | tail -9
