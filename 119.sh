uptime; ps aux -r | head -6 | cut -c1-130
pbpaste; echo; foto depois-u
fechar; sleep 1
PID=$(pgrep -f "IsiX DICOM Viewer.app/Contents/MacOS/")
( sample $PID 14 5 -file am.txt >/dev/null 2>&1 & )
sleep 0.5; echo "link: $(agora)"; open "isix://?methodName=DisplayStudy&AccessionNumber=PL01261229"
for i in $(seq 1 26); do sleep 0.5; echo "$(agora) $(imagens)"; done | awk '$2 != p {print; p = $2}'
sleep 2; diario 30s 8; uptime
python3 - <<'PY'
import re
# A linha principal: funções do IsiX, do complemento e do sistema com mais tempo dentro da linha principal.
linhas = open("am.txt", errors="replace").read().split("\n")
ini = next(i for i, l in enumerate(linhas) if "com.apple.main-thread" in l)
prof = []; tot = {}
for l in linhas[ini:]:
    if not l.strip(): break
    m = re.match(r"^([ +!:|]*)(\d+) (.*?)  \(in (.*?)\)", l)
    if not m: 
        if re.match(r"^    \d+ Thread", l) and l != linhas[ini]: break
        continue
    d, n, f, im = len(m[1]), int(m[2]), m[3], m[4]
    while prof and prof[-1][0] >= d: prof.pop()
    if (f, im) not in [p[1] for p in prof]: tot[(f, im)] = tot.get((f, im), 0) + n
    prof.append((d, (f, im)))
topo = max(tot.values())
print("amostras", topo)
for (f, im), n in sorted(tot.items(), key=lambda x: -x[1])[:400]:
    if im in ("IsiX DICOM Viewer", "NeuroLaudo") and n > topo * 0.02: print(f"{100*n/topo:5.1f}% {im[:10]:10} {f[:120]}")
PY
