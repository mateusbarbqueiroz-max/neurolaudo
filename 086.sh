# De novo, com outro paciente: o exame atual vem do PACS de teste, se arruma, e U traz o anterior.
source "$RUNNER_TEMP/passos/compilar.sh"; renovar
diario() { log show --last ${1:-1m} --style compact --predicate 'subsystem == "app.neurolaudo.isixplugin"' 2>/dev/null | cut -c12-24,81-230 | tail -${2:-8}; }
paciente() {
  pkill -f fake_pacs.py; rm -rf "$RUNNER_TEMP/pacs"; python "$RAIZ/engine/scripts/make_phantom.py" --rm "$RUNNER_TEMP/pacs" >/dev/null 2>&1
  python - "$RUNNER_TEMP/pacs" $1 <<'P'
import pathlib, sys, pydicom
for f in pathlib.Path(sys.argv[1]).rglob("*.dcm"):
    d = pydicom.dcmread(f); d.PatientID = sys.argv[2]; d.PatientName = "FANTOMA^" + sys.argv[2]; d.save_as(f)
P
  nohup python "$RUNNER_TEMP/passos/fake_pacs.py" "$RUNNER_TEMP/pacs" --ae PACSFALSO --porta 11112 --pausa 0.05 --destino ISIXTESTE=127.0.0.1:11113 > "$RUNNER_TEMP/pacs.txt" 2>&1 &
  sleep 3
}
uid() { python -c "import glob, pydicom; print(pydicom.dcmread(sorted(glob.glob('$RUNNER_TEMP/pacs/$1/01/*.dcm'))[0]).StudyInstanceUID)"; }
paciente P7001
t0=$(date +%s); open "osirix://?methodName='Retrieve'&retrieveOnlyIfNeeded='yes'&ServerName='PACSFALSO'&filterKey='StudyInstanceUID'&filterValue='$(uid atual)'&then=Open"
b=-1; for i in $(seq 1 14); do sleep 1.5; a=$(imagens); [ "$a" -gt 2 ] && [ "$a" = "$b" ] && break; b=$a; done; echo "atual em $(( $(date +%s) - t0 )) s: $a janelas"; foto v1
diario 1m 12
