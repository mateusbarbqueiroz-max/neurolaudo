sw_vers -productVersion
ls /System/Library/ExtensionKit/Extensions | grep -i "timemachine\|security\|privacy\|FileVault\|General" | head
cat > "$RUNNER_TEMP/loc.py" <<'P'
import plistlib, sys, glob, re
for base in glob.glob("/System/Library/ExtensionKit/Extensions/*TimeMachine*.appex/Contents/Resources/*.loctable") + glob.glob("/System/Library/ExtensionKit/Extensions/SecurityPrivacyExtension.appex/Contents/Resources/*.loctable"):
    try: d = plistlib.load(open(base, "rb"))
    except Exception as e: print("erro", base, e); continue
    pt = d.get("pt_BR") or d.get("pt-BR") or d.get("pt") or {}
    en = d.get("en") or {}
    print("==", base.split("/")[-4], base.split("/")[-1], len(pt))
    for k, v in pt.items():
        e = en.get(k, "")
        if isinstance(v, str) and re.search(r"Options|Exclude|FileVault|Turn On|Add Backup|Time Machine$|Done|Save", str(e)) and len(v) < 90: print("  ", str(e)[:70], "->", v)
P
python3 "$RUNNER_TEMP/loc.py" | head -70
