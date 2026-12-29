source "$RUNNER_TEMP/passos/compilar.sh"
python "$RAIZ/engine/scripts/make_phantom.py" --rm "$RUNNER_TEMP/pacs" >/dev/null 2>&1; E=$(python -c "import glob, pydicom; print(pydicom.dcmread(sorted(glob.glob('$RUNNER_TEMP/pacs/atual/01/*.dcm'))[0]).StudyInstanceUID)")
nohup python "$RAIZ/engine/scripts/fake_pacs.py" "$RUNNER_TEMP/pacs/atual" --ae PACSFALSO --porta 11112 --destino ISIXTESTE=127.0.0.1:11113 > "$RUNNER_TEMP/pacs.txt" 2>&1 &
renovar; abrir PL01261229 3; sleep 1; foto q1
open "osirix://?methodName='Retrieve'&retrieveOnlyIfNeeded='yes'&ServerName='PACSFALSO'&filterKey='StudyInstanceUID'&filterValue='$E'&then=Open"; sleep 3; echo "avisos: $(permitir)"; sleep 3; foto q2; sleep 7; foto q3; sleep 5; foto q4
teclar j; sleep 3; foto q5; teclar n; sleep 0.2; teclar x; sleep 1.5; foto q6
cat "$RUNNER_TEMP/pacs.txt" | tail -5; registro 2m | tail -9
