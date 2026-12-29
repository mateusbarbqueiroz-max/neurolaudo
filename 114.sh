cd ~/Library/Logs/DiagnosticReports; f=$(ls -t iconservicesagent*.ips | head -1); python3 - "$f" <<'PY'
import json, sys
t = open(sys.argv[1]).read(); cab, corpo = t.split("\n", 1); d = json.loads(corpo)
print(d.get("exception"), d.get("termination"), d.get("asi"))
q = d["threads"][d["faultingThread"]]; im = d["usedImages"]
for f in q["frames"][:22]: print(im[f["imageIndex"]].get("name"), f.get("symbol"), f.get("symbolLocation"))
PY
ls /var/folders/*/*/C/com.apple.iconservices* -d 2>/dev/null | head -4; ls -d /Library/Caches/com.apple.iconservices.store 2>/dev/null; launchctl print gui/$(id -u)/com.apple.iconservices.iconservicesagent 2>/dev/null | grep -E "state|runs|last exit" | head
