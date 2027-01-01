python3 -m pip install -q pylibjpeg pylibjpeg-openjpeg 2>&1 | tail -1
rm -rf "$RUNNER_TEMP/j2k"; mkdir -p "$RUNNER_TEMP/j2k"; python3 "${GITHUB_WORKSPACE}/engine/scripts/make_worklist.py" "$RUNNER_TEMP/j2k" rm-coluna-partes rm-coluna-partes-anterior | tail -2
python3 - "$RUNNER_TEMP/j2k" <<'P'
import sys, glob, os, pydicom
from pydicom.uid import JPEG2000Lossless
n = 0
for f in glob.glob(sys.argv[1] + "/**/*", recursive=True):
    if not os.path.isfile(f): continue
    try: d = pydicom.dcmread(f)
    except Exception: continue
    if "PixelData" not in d: continue
    d.compress(JPEG2000Lossless, encoding_plugin="pylibjpeg"); d.save_as(f); n += 1
print(n, "imagens em JPEG 2000, bits", d.BitsStored, "sinal", d.PixelRepresentation)
P
open -a "$APP" "$RUNNER_TEMP/j2k"; sleep 45; clicar_isix "OK" 2>/dev/null | tail -1; sqlite3 "$(find "$BANCO" -name Database.sql | head -1)" 'select ZACCESSIONNUMBER, ZNAME, ZNUMBEROFIMAGES from ZSTUDY order by 1'
ls "$BANCO/IsiX Data/DATABASE.noindex" 2>/dev/null | head -3
