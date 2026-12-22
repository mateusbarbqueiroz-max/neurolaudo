"""Junta à medida da rede, num exame da repetição (lesoes.yml), o volume com cada sinal mínimo, com a função do NeuroLaudo."""
import argparse
import json
import sys
from pathlib import Path

import nibabel as nib

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from neurolaudo.lesions.pipeline import bright_lesions, measure_mask  # noqa: E402

LIMITS = (1.1, 1.2, 1.3, 1.4, 1.5)

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    for name in ("flair", "seg", "json", "sujeito", "sessao", "serie", "saida"):
        parser.add_argument("--" + name, required=True)
    args = parser.parse_args()
    row = json.loads(Path(args.json).read_text(encoding="utf-8"))
    row.update(sujeito=args.sujeito, sessao=args.sessao, aparelho=args.sessao[:-3], repeticao=args.sessao[-3:], serie=args.serie)
    image, seg = nib.load(args.flair), nib.load(args.seg)
    for limit in LIMITS:
        mask, limited = bright_lesions(seg, image, limit)
        if not limited:
            raise SystemExit("sem substância branca normal na segmentação")
        row[f"sinal_{limit}_ml"] = round(measure_mask(mask, image)[0], 3)
    Path(args.saida).write_text(json.dumps(row, ensure_ascii=False), encoding="utf-8")
    print("SINAL " + json.dumps(row, ensure_ascii=False), flush=True)
