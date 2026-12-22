"""Acurácia da rede das lesões no FLAIR contra a marcação manual do desafio MICCAI WMH 2017. Uso em pesquisa.

Dados: https://doi.org/10.34894/AECRSD (CC BY-NC 4.0). As imagens não saem do servidor de teste: só os números.
Na marcação manual, 1 = lesão de substância branca presumida vascular e 2 = outra patologia. Como no desafio,
os voxels com 2 ficam fora da conta.

  medir   --ficha ficha.json --parte 0 --partes 17 --codigo PASTA --modelo ARQ.pth --saida linhas.json [--limite N]
  resumo  linhas-*.json
"""
from __future__ import annotations

import argparse
import json
import subprocess
import sys
import tempfile
import time
import urllib.request
from pathlib import Path

import nibabel as nib
import numpy as np
from scipy import ndimage

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from neurolaudo.lesions.pipeline import WMH_LABEL, to_input_grid  # noqa: E402

URL = "https://dataverse.nl/api/access/datafile/{}"
FULL = np.ones((3, 3, 3))


def dice(a: np.ndarray, b: np.ndarray) -> float | None:
    total = int(a.sum()) + int(b.sum())
    return None if total == 0 else 2.0 * int((a & b).sum()) / total


def agreement(found: np.ndarray, manual: np.ndarray, voxel_ml: float) -> dict:
    """Concordância entre a máscara encontrada e os rótulos manuais (0, 1, 2) na mesma grade."""
    if found.shape != manual.shape:
        raise ValueError(f"grades diferentes: {found.shape} e {manual.shape}")
    truth = manual == 1
    found = found & (manual != 2)
    true_foci, n_true = ndimage.label(truth, structure=FULL)
    found_foci, n_found = ndimage.label(found, structure=FULL)
    hit = np.unique(true_foci[found & truth])
    right = np.unique(found_foci[found & truth])
    sizes = np.bincount(true_foci.ravel(), minlength=n_true + 1) * voxel_ml
    detected = np.zeros(n_true + 1, dtype=bool)
    detected[hit] = True
    large = np.flatnonzero(sizes[1:] >= 0.1) + 1        # focos de 0,1 mL ou mais (esfera de cerca de 6 mm)
    both = int((found & truth).sum())
    return {
        "manual_ml": float(truth.sum()) * voxel_ml, "rede_ml": float(found.sum()) * voxel_ml,
        "outra_ml": float((manual == 2).sum()) * voxel_ml, "dice": dice(found, truth),
        "sensibilidade_voxel": both / int(truth.sum()) if truth.any() else None,
        "precisao_voxel": both / int(found.sum()) if found.any() else None,
        "focos_manual": int(n_true), "focos_manual_achados": int(len(hit)),
        "focos_grandes": int(len(large)), "focos_grandes_achados": int(detected[large].sum()),
        "focos_rede": int(n_found), "focos_rede_certos": int(len(right)),
    }


def best_shift(found: np.ndarray, manual: np.ndarray, reach=(3, 3, 1)) -> dict:
    """Deslocamento (em voxels) da máscara que dá o maior Dice. Longe de zero = desalinhamento, não erro da rede."""
    truth, found = manual == 1, found & (manual != 2)
    best = {"dice": -1.0, "voxels": [0, 0, 0]}
    if not truth.any() or not found.any():
        return best
    for i in range(-reach[0], reach[0] + 1):
        for j in range(-reach[1], reach[1] + 1):
            for k in range(-reach[2], reach[2] + 1):
                value = dice(np.roll(found, (i, j, k), axis=(0, 1, 2)), truth)
                if value > best["dice"]:
                    best = {"dice": value, "voxels": [i, j, k]}
    return best


def brightness(image: np.ndarray, brain: np.ndarray, found: np.ndarray, manual: np.ndarray) -> dict:
    """Sinal mediano no FLAIR, em relação à mediana do encéfalo, nos voxels de acordo e de desacordo."""
    truth = manual == 1
    base = float(np.median(image[brain & ~truth & ~found])) or 1.0
    groups = {"acordo": found & truth, "perdidos": truth & ~found, "a_mais": found & (manual == 0)}
    return {k: round(float(np.median(image[m])) / base, 2) if m.any() else None for k, m in groups.items()}


THRESHOLDS = [0.0] + [round(1.0 + 0.1 * i, 1) for i in range(13)]


def signal_thresholds(image: np.ndarray, white: np.ndarray, found: np.ndarray, manual: np.ndarray, voxel_ml: float) -> dict:
    """Volume e Dice se só valessem os voxels com sinal de pelo menos t vezes a mediana da substância branca normal
    (a que a própria rede rotulou). Chave = t; 0 = sem limite."""
    base = float(np.median(image[white & ~found]))
    truth, found = manual == 1, found & (manual != 2)
    out = {}
    for t in THRESHOLDS:
        kept = found & (image >= t * base) if t else found
        out[str(t)] = [round(float(kept.sum()) * voxel_ml, 3), dice(kept, truth)]
    return out


def exams(record: dict) -> dict[str, dict[str, int]]:
    """Pasta do exame -> arquivos necessários (identificador no Dataverse)."""
    out: dict[str, dict[str, int]] = {}
    for f in record["data"]["latestVersion"]["files"]:
        folder, name, number = f.get("directoryLabel") or "", f["dataFile"]["filename"], f["dataFile"]["id"]
        if folder.startswith(("training/", "test/")):
            if folder.endswith("/orig") and name == "FLAIR.nii.gz":
                out.setdefault(folder[: -len("/orig")], {})["flair"] = number
            elif name == "wmh.nii.gz":
                out.setdefault(folder, {})["manual"] = number
        elif folder.startswith("additional_annotations/") and name.endswith(".nii.gz"):
            observer, rest = folder.split("/")[1], "/".join(folder.split("/")[2:])
            out.setdefault(rest, {})[observer] = number
    return {k: v for k, v in sorted(out.items()) if "flair" in v and "manual" in v}


def fetch(number: int, path: Path) -> Path:
    if path.exists():
        return path
    waits = (10, 20, 40, 60, 90, 120, 180, 240, 300)      # o servidor dos dados às vezes fica fora do ar por minutos
    for attempt in range(len(waits) + 1):
        try:
            with urllib.request.urlopen(URL.format(number), timeout=120) as answer:
                content = answer.read()
            if content[:2] != b"\x1f\x8b":        # sob carga, o servidor responde uma página de erro com código 200
                raise OSError("o servidor não devolveu uma imagem")
            part = path.with_name(path.name + ".parte")
            part.write_bytes(content)
            part.rename(path)
            return path
        except OSError:
            if attempt == len(waits):
                raise
            time.sleep(waits[attempt])
    return path


def measure(args) -> int:
    listed = exams(json.loads(Path(args.ficha).read_text(encoding="utf-8")))
    chosen = list(listed)[args.parte:: args.partes][: args.limite or None]
    print(f"exames na ficha: {len(listed)}; nesta parte: {len(chosen)}", flush=True)
    rows, failures = [], 0
    for name in chosen:
        files = listed[name]
        with tempfile.TemporaryDirectory() as folder:
            # Com --guardar, imagem, marcação e segmentação ficam no cache do servidor (não publicado): refazer as
            # contas não baixa nem segmenta de novo.
            work = Path(args.guardar).resolve() / name.replace("/", "_").replace(" ", "_") if args.guardar else Path(folder)
            try:
                work.mkdir(parents=True, exist_ok=True)
                flair, manual_path = fetch(files["flair"], work / "flair.nii.gz"), fetch(files["manual"], work / "m.nii.gz")
                started = time.monotonic()
                if not (work / "v.json").exists():       # gravado por último: existe = segmentação completa
                    done = subprocess.run([sys.executable, "-m", "neurolaudo.lesions.wmh", "--codigo", args.codigo, "--modelo", args.modelo,
                                           "--i", str(flair), "--o", str(work / "seg.nii.gz"), "--json", str(work / "v.json")],
                                          cwd=str(Path(__file__).resolve().parents[1]), capture_output=True, text=True)
                    if done.returncode:
                        raise RuntimeError(" ".join((done.stdout + done.stderr)[-600:].split()))
                image, manual_image = nib.load(str(flair)), nib.load(str(manual_path))
                if not np.allclose(image.affine, manual_image.affine, atol=0.05):
                    raise ValueError("FLAIR e marcação manual em posições diferentes")
                manual = np.rint(np.asarray(manual_image.dataobj)).astype(np.int16)
                voxel_ml = float(np.prod(image.header.get_zooms()[:3])) / 1000
                seg_image = nib.load(str(work / "seg.nii.gz"))
                found = to_input_grid(seg_image, image)
                row = {"exame": name, "voxel_mm": [round(float(z), 2) for z in image.header.get_zooms()[:3]],
                       **agreement(found, manual, voxel_ml),
                       "medida_ml": json.loads((work / "v.json").read_text())["lesoes_ml"], "tempo_s": round(time.monotonic() - started)}
                row["deslocamento"] = best_shift(found, manual)
                labels = np.asarray(seg_image.dataobj)
                white = nib.Nifti1Image(np.isin(labels, (2, 41)).astype(np.int16) * WMH_LABEL, seg_image.affine)
                row["limites"] = signal_thresholds(np.asarray(image.dataobj, dtype=np.float32), to_input_grid(white, image),
                                                   found, manual, voxel_ml)
                anything = nib.Nifti1Image((np.asarray(seg_image.dataobj) > 0).astype(np.int16) * WMH_LABEL, seg_image.affine)
                row["sinal"] = brightness(np.asarray(image.dataobj, dtype=np.float32), to_input_grid(anything, image), found, manual)
                for observer in sorted(k for k in files if k.startswith("observer")):
                    other = np.rint(np.asarray(nib.load(str(fetch(files[observer], work / (observer + ".nii.gz")))).dataobj)).astype(np.int16)
                    if other.shape == manual.shape:
                        row[observer] = {k: v for k, v in agreement(other == 1, manual, voxel_ml).items() if k in ("dice", "rede_ml")}
                rows.append(row)
                print("LINHA " + json.dumps(row, ensure_ascii=False), flush=True)
            except Exception as error:  # um exame com problema não derruba os outros; conta e aparece no resumo
                failures += 1
                rows.append({"exame": name, "erro": str(error)[-600:]})
                print(f"FALHA {name}: {error}", flush=True)
    Path(args.saida).write_text(json.dumps(rows, ensure_ascii=False), encoding="utf-8")
    return 1 if failures and failures == len(chosen) else 0


def describe(rows: list[dict]) -> dict:
    manual = np.array([r["manual_ml"] for r in rows])
    found = np.array([r["medida_ml"] for r in rows])
    change = found - manual
    total = lambda key: sum(r[key] for r in rows)  # noqa: E731
    middle = lambda key: float(np.median([r[key] for r in rows if r[key] is not None]))  # noqa: E731
    return {
        "exames": len(rows), "manual_mediana_ml": float(np.median(manual)), "rede_mediana_ml": float(np.median(found)),
        "diferenca_media_ml": float(change.mean()), "diferenca_mediana_ml": float(np.median(change)),
        "limites_95_ml": [float(change.mean() - 1.96 * change.std(ddof=1)), float(change.mean() + 1.96 * change.std(ddof=1))]
        if len(rows) > 1 else None,
        "erro_absoluto_mediano_ml": float(np.median(np.abs(change))),
        "correlacao": float(np.corrcoef(manual, found)[0, 1]) if len(rows) > 2 else None,
        "dice_mediano": middle("dice"), "sensibilidade_voxel_mediana": middle("sensibilidade_voxel"),
        "precisao_voxel_mediana": middle("precisao_voxel"),
        "focos_achados": total("focos_manual_achados") / max(1, total("focos_manual")),
        "focos_grandes_achados": total("focos_grandes_achados") / max(1, total("focos_grandes")),
        "focos_da_rede_certos": total("focos_rede_certos") / max(1, total("focos_rede")),
    }


def threshold_table(rows: list[dict]) -> dict:
    """Escolhe o limite de sinal nos exames de treino e mede nos de teste."""
    def of(group, t):
        manual = np.array([r["manual_ml"] for r in group])
        volume = np.array([r["limites"][t][0] for r in group])
        few = manual < 5
        return {"dice_mediano": round(float(np.median([r["limites"][t][1] or 0 for r in group])), 3),
                "erro_absoluto_mediano_ml": round(float(np.median(np.abs(volume - manual))), 2),
                "diferenca_mediana_ml": round(float(np.median(volume - manual)), 2),
                "limites_95_ml": [round(float((volume - manual).mean() + s * 1.96 * (volume - manual).std(ddof=1)), 1) for s in (-1, 1)],
                "correlacao": round(float(np.corrcoef(manual, volume)[0, 1]), 3),
                "pouca_lesao_acima_de_10": f"{int((few & (volume > 10)).sum())}/{int(few.sum())}"}
    train = [r for r in rows if r["exame"].startswith("training/")]
    test = [r for r in rows if r["exame"].startswith("test/")]
    if len(train) < 3 or len(test) < 3:
        return {}
    curve = {str(t): of(train, str(t)) for t in THRESHOLDS}
    best = max(curve, key=lambda t: curve[t]["dice_mediano"])
    return {"treino": curve, "escolhido": best, "teste_sem_limite": of(test, "0.0"), "teste_com_limite": of(test, best)}


def scanner(name: str) -> str:
    parts = name.split("/")
    return "/".join(parts[1:-1])


def summary(args) -> int:
    rows = [r for path in args.arquivos for r in json.loads(Path(path).read_text(encoding="utf-8"))]
    failed = [r for r in rows if "erro" in r]
    good = [r for r in rows if "erro" not in r]
    out = {"falhas": [r["exame"] for r in failed], "todos": describe(good)}
    for name in sorted({scanner(r["exame"]) for r in good}):
        out["aparelho " + name] = describe([r for r in good if scanner(r["exame"]) == name])
    for title, low, high in (("menos de 5 mL", 0, 5), ("5 a 15 mL", 5, 15), ("mais de 15 mL", 15, 1e9)):
        group = [r for r in good if low <= r["manual_ml"] < high]
        if group:
            out["manual " + title] = describe(group)
    for observer in ("observer_o3", "observer_o4"):
        values = [r[observer]["dice"] for r in good if observer in r and r[observer]["dice"] is not None]
        if values:
            same = [r["dice"] for r in good if observer in r and r["dice"] is not None]
            out[observer] = {"exames": len(values), "dice_mediano_entre_observadores": float(np.median(values)),
                             "dice_mediano_da_rede_nos_mesmos": float(np.median(same))}
    out["limite de sinal"] = threshold_table(good)
    for key, value in out.items():
        print("RESUMO", key, json.dumps(value, ensure_ascii=False))
    Path(args.saida).write_text(json.dumps({"resumo": out, "exames": rows}, ensure_ascii=False, indent=1), encoding="utf-8")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    commands = parser.add_subparsers(dest="comando", required=True)
    m = commands.add_parser("medir")
    for name in ("ficha", "codigo", "modelo", "saida"):
        m.add_argument("--" + name, required=True)
    m.add_argument("--parte", type=int, default=0)
    m.add_argument("--partes", type=int, default=1)
    m.add_argument("--limite", type=int, default=0)
    m.add_argument("--guardar")
    m.set_defaults(run=measure)
    r = commands.add_parser("resumo")
    r.add_argument("arquivos", nargs="+")
    r.add_argument("--saida", default="acuracia.json")
    r.set_defaults(run=summary)
    args = parser.parse_args()
    return args.run(args)


if __name__ == "__main__":
    sys.exit(main())
