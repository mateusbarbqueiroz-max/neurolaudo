# PACS fora do ar e um servidor inalcançável na lista: a busca automática não pode abrir janela nem travar a leitura.
source "$RUNNER_TEMP/passos/compilar.sh"
diario() { log show --last ${1:-1m} --style compact --predicate 'subsystem == "app.neurolaudo.isixplugin"' 2>/dev/null | cut -c12-24,81-230 | tail -${2:-8}; }
pkill -f fake_pacs.py; rm -rf "$RUNNER_TEMP/novo"; python "$RAIZ/engine/scripts/make_phantom.py" --rm "$RUNNER_TEMP/novo" >/dev/null 2>&1
python - "$RUNNER_TEMP/novo" P7002 <<'P'
import pathlib, sys, pydicom
for f in pathlib.Path(sys.argv[1]).rglob("*.dcm"):
    d = pydicom.dcmread(f); d.PatientID = sys.argv[2]; d.PatientName = "FANTOMA^" + sys.argv[2]; d.AccessionNumber = "PL70020000"; d.save_as(f)
P
sed 's/TransferSyntax = 0;})/TransferSyntax = 0;}, {Activated = 1; AETitle = LONGE; Address = "10.255.255.1"; Port = 104; Description = "Fora do ar"; QR = 1; Send = 1; retrieveMode = 0; TransferSyntax = 0;})/' "$RUNNER_TEMP/abrir.sh" > "$RUNNER_TEMP/abrir2.sh"; grep -c LONGE "$RUNNER_TEMP/abrir2.sh"
pkill -f "IsiX DICOM Viewer" ; sleep 3; bash "$RUNNER_TEMP/abrir2.sh"; sleep 8; frente
open -a "$APP" "$RUNNER_TEMP/novo/atual"; sleep 3; clicar_isix "Copiar links"; sleep 6
abrir PL70020000; sleep 2; foto f1; janelas | grep "^- " | head -12
teclar u; sleep 1.2; foto f2; sleep 14; foto f3; diario 1m 10
