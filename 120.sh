cat > "$RUNNER_TEMP/perfil.py" <<'FIMPY'
import re, sys
# Tempo dentro da linha principal por função, do arquivo do comando `sample`.
linhas = open(sys.argv[1], errors="replace").read().split("\n")
ini = next((i for i, l in enumerate(linhas) if "com.apple.main-thread" in l), None)
if ini is None: sys.exit("sem a linha principal: " + " | ".join(linhas[:3]))
corte = float(sys.argv[2]) if len(sys.argv) > 2 else 2
prof, tot = [], {}
for l in linhas[ini:]:
    m = re.match(r"^([ +!:|]*)(\d+) (.*)$", l)
    if not m: break
    if len(prof) and re.match(r"^    \d+ Thread", l): break
    f = re.sub(r"\s+\[0x.*", "", m[3]); f = re.sub(r" \+ [\d,.]+$", "", f)
    d, n = len(m[1]), int(m[2])
    while prof and prof[-1][0] >= d: prof.pop()
    if f not in [p[1] for p in prof]: tot[f] = tot.get(f, 0) + n
    prof.append((d, f))
topo = max(tot.values()); print("amostras", topo)
for f, n in sorted(tot.items(), key=lambda x: -x[1]):
    if n >= topo * corte / 100 and ("in IsiX" in f or "in NeuroLaudo" in f or "(in " not in f): print(f"{100*n/topo:5.1f}% {f[:150]}")
print("--- sistema")
for f, n in [x for x in sorted(tot.items(), key=lambda x: -x[1]) if "in IsiX" not in x[0] and "in NeuroLaudo" not in x[0]][:60]:
    if n >= topo * corte / 100: print(f"{100*n/topo:5.1f}% {f[:130]}")
FIMPY
python3 "$RUNNER_TEMP/perfil.py" "$RUNNER_TEMP/saida/119/am.txt" 3; foto agora
