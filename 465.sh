python3 - <<'P'
import plistlib
b = "/System/Library/ExtensionKit/Extensions/TimeMachineSettings.appex/Contents/Resources/Localizable.loctable"
d = plistlib.load(open(b, "rb")); pt = d.get("pt_BR") or d.get("pt") or {}
print([k for k in d.keys()][:60])
for k, v in pt.items():
    if isinstance(v, str) and len(v) < 120 and any(x in v.lower() for x in ("xclu", "opç", "adicionar", "backup de")): print("  ", k[:50], "->", v)
P
