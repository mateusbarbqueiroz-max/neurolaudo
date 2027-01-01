SQL="$(find "$BANCO" -name Database.sql | head -1)"; X=$(sqlite3 "$SQL" "select ZACCESSIONNUMBER from ZSTUDY where ZACCESSIONNUMBER like 'PL14%' order by 1 desc limit 1"); echo "exame $X"
abrir "$X" 4; sleep 6; cortes | head -12; sete 32 "" 2>/dev/null; teclar u; sleep 12; foto depoisU; cortes | head -12; registro 3m | grep -i "sagit\|nível\|anterior\|formato" | tail -8 | cut -c1-260
python3 - "$BANCO" <<'P'
import sys, glob, collections, pydicom
c = collections.Counter()
for f in glob.glob(sys.argv[1] + "/IsiX Data/DATABASE.noindex/**/*.dcm", recursive=True):
    try: d = pydicom.dcmread(f, stop_before_pixels=True)
    except Exception: continue
    if str(d.get("AccessionNumber", "")).startswith("PL14"): c[d.file_meta.TransferSyntaxUID.name] += 1
print(dict(c))
P
