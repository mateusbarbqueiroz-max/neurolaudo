"""O limite de repetição da volumetria muda com a idade, ou em 1,5 T? Resume o que validate_retest.py mediu.

Uso: python retest_by_age.py PASTA_COM_OS_JSON PASTA_DE_SAIDA

Dois bancos públicos (ver o trabalho `repeticao-idade` de volumetria.yml):
  - PAGB: ds005405 (OpenNeuro, CC0), 101 adultos de 21 a 79 anos, 4 T1 cada um, da mesma sequência: 2 dias, 2 por dia (o primeiro
    em jejum, o segundo depois de uma bebida de glicose ou de cetona), com a pessoa reposicionada entre eles;
  - EDIN: ds000114, 10 pessoas de 50 a 58 anos, 2 T1 com dias de intervalo, em 1,5 T (GE).

Para cada faixa de idade, o desvio dentro da pessoa e o limite de 95 % da diferença entre dois exames (2,77 × dp), como em
retest_summary.py, com o intervalo de confiança de 95 % (sorteio das pessoas com reposição). Um exame que saiu errado (movimento,
corte) fica na conta: na rotina ele também existe.

Grava repeticao-idade.json, repeticao-idade.txt e repeticao-idade-exames.csv.
"""
from __future__ import annotations

import csv
import json
import math
import random
import sys
from collections import defaultdict
from pathlib import Path

from neurolaudo.volumetry.history import DEFAULT_REPEATABILITY
from neurolaudo.volumetry.norms import load_norms

sys.path.insert(0, str(Path(__file__).parent))
from retest_summary import FACTOR, VARIANTS, br, within  # noqa: E402

BANDS = {"21 a 39 anos": (0, 40), "40 a 59 anos": (40, 60), "60 a 79 anos": (60, 200)}
DRAWS = 2000


def interval(groups: list[list[float]]) -> tuple[float, float]:
    """Intervalo de 95 % do limite, sorteando as pessoas com reposição."""
    parts = []
    for values in groups:
        logs = [math.log(v) for v in values]
        mean = sum(logs) / len(logs)
        parts.append((sum((x - mean) ** 2 for x in logs), len(logs) - 1))
    draw = random.Random(1)
    limits = []
    for _ in range(DRAWS):
        picked = [parts[draw.randrange(len(parts))] for _ in parts]
        limits.append(100 * FACTOR * math.sqrt(sum(s for s, _ in picked) / sum(n for _, n in picked)))
    limits.sort()
    return limits[round(0.025 * (DRAWS - 1))], limits[round(0.975 * (DRAWS - 1))]


def summary(groups: list[list[float]]) -> dict:
    low, high = interval(groups)
    return within(groups) | {"ic95_pct": [round(low, 2), round(high, 2)]}


def main(argv: list[str]) -> int:
    folder, out = Path(argv[1]), Path(argv[2])
    out.mkdir(parents=True, exist_ok=True)
    records = [json.loads(p.read_text(encoding="utf-8")) for p in sorted(folder.rglob("*_*.json"))]
    records = [r for r in records if "volumes_mm3" in r]
    if not records:
        print("Nenhum exame medido.")
        return 1
    norms = load_norms()
    titles = {s.id: s.title for s in norms.structures} | {"icv": "Volume intracraniano"}
    people: dict[tuple[str, str], dict[str, dict]] = defaultdict(dict)
    for r in records:
        people[(r["aparelho"], r["sujeito"])][r["repeticao"]] = r
    main_bank = {k: v for k, v in people.items() if k[0] == "PAGB"}
    low_field = [v for k, v in people.items() if k[0] == "EDIN" and len(v) >= 2]
    used = json.loads(Path(DEFAULT_REPEATABILITY).read_text(encoding="utf-8"))["variantes"]

    result: dict = {"exames": len(records), "pessoas": len(people), "variantes": {}}
    lines = [f"Limite de repetição por idade e em 1,5 T: {len(records)} exames de {len(people)} voluntários públicos.",
             "Limite: diferença entre dois exames da mesma pessoa que só a repetição explica em 95 % das vezes; entre parênteses, o",
             "intervalo de confiança de 95 %. «Em uso»: o limite do mesmo aparelho que o motor usa (ON-Harmony, 19 a 50 anos, 3 T).", ""]
    for variant, (field, caption) in VARIANTS.items():
        columns = [f"{name} ({sum(1 for v in main_bank.values() if a <= next(iter(v.values()))['idade'] < b)})"
                   for name, (a, b) in BANDS.items()]
        lines += [caption, f"{'':28s}{'em uso':>9s}" + "".join(f"{c:>26s}" for c in columns) + f"{'1,5 T (' + str(len(low_field)) + ')':>26s}"]
        table = {}
        for sid in [s.id for s in norms.structures] + (["icv"] if variant == "bruto" else []):
            def value(r):
                return r["icv_mm3"] if sid == "icv" else r[field][sid]
            row = {}
            for name, (a, b) in BANDS.items():
                groups = [[value(r) for r in v.values()] for v in main_bank.values()
                          if len(v) >= 2 and a <= next(iter(v.values()))["idade"] < b]
                row[name] = summary(groups) if len(groups) >= 3 else None
            row["1,5 T"] = summary([[value(r) for r in v.values()] for v in low_field]) if len(low_field) >= 3 else None
            table[sid] = row
            current = ((used.get(variant) or {}).get(sid) or {}).get("mesmo_aparelho", {}).get("limite_pct")
            lines.append(f"{titles[sid]:28s}{'-' if current is None else '±' + br(current):>9s}" + "".join(
                f"{'-' if c is None else '±' + br(c['limite_pct']) + ' (' + br(c['ic95_pct'][0]) + ' a ' + br(c['ic95_pct'][1]) + ')':>26s}"
                for c in row.values()))
        result["variantes"][variant] = table
        lines.append("")

    # No mesmo dia ou em dias diferentes, e se a bebida entre os dois exames do dia muda o volume.
    lines += ["Todas as idades, volume ajustado: limite no mesmo dia e entre dias; e quanto o segundo exame do dia difere do primeiro (média ± erro).",
              f"{'':28s}{'mesmo dia':>12s}{'outro dia':>12s}{'2º - 1º':>20s}"]
    days = {}
    for structure in norms.structures:
        same, other, shift = [], [], []
        for v in main_bank.values():
            logs = {k: math.log(r["ajustados_mm3"][structure.id]) for k, r in v.items()}
            pairs = [(x, y) for i, x in enumerate(sorted(logs)) for y in sorted(logs)[i + 1:]]
            for x, y in pairs:
                together = (x, y) in (("001", "002"), ("003", "004"))
                (same if together else other).append((logs[y] - logs[x]) ** 2)
                if together:
                    shift.append(100 * (logs[y] - logs[x]))
        mean = sum(shift) / len(shift)
        error = math.sqrt(sum((x - mean) ** 2 for x in shift) / (len(shift) - 1) / len(shift))
        limits = [100 * 1.96 * math.sqrt(sum(x) / len(x)) for x in (same, other)]
        days[structure.id] = {"mesmo_dia": round(limits[0], 2), "outro_dia": round(limits[1], 2), "segundo_menos_primeiro": round(mean, 2), "erro": round(error, 2)}
        lines.append(f"{structure.title:28s}{'±' + br(limits[0]):>12s}{'±' + br(limits[1]):>12s}{br(mean, 2) + ' ± ' + br(error, 2):>20s}")
    result["dias"] = days
    text = "\n".join(lines)
    print(text)
    (out / "repeticao-idade.txt").write_text(text + "\n", encoding="utf-8")
    (out / "repeticao-idade.json").write_text(json.dumps(result, ensure_ascii=False, indent=1), encoding="utf-8")
    with open(out / "repeticao-idade-exames.csv", "w", newline="", encoding="utf-8") as fh:
        writer = csv.writer(fh)
        ids = [s.id for s in norms.structures]
        writer.writerow(["sujeito", "aparelho", "repeticao", "sexo", "idade", "icv_mm3", "tempo_s"] + [f"{i}_mm3" for i in ids] + [f"{i}_ajustado" for i in ids])
        for r in records:
            writer.writerow([r["sujeito"], r["aparelho"], r["repeticao"], r["sexo"], r["idade"], round(r["icv_mm3"], 1), r["tempo_s"]]
                            + [round(r["volumes_mm3"][i], 1) for i in ids] + [round(r["ajustados_mm3"][i], 1) for i in ids])
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
