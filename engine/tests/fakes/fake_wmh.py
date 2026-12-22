"""Faz de conta que é o WMH-SynthSeg por fatias (neurolaudo/lesions/wmh.py). Só para testes do encanamento.

Grava os rótulos numa grade diferente da do FLAIR (orientação RAS, como a rede devolve): "lesão" (77) onde o valor
passa de 110, "substância branca" (2) onde passa de 50. O volume vem do número de voxels de lesão.
"""
import argparse
import json
import os
import sys

import nibabel as nib
import numpy as np

parser = argparse.ArgumentParser()
for name in ("--i", "--o", "--json", "--threads", "--codigo", "--modelo"):
    parser.add_argument(name)
args = parser.parse_args()
if os.environ.get("FAKE_FAIL"):
    print("erro simulado da rede")
    sys.exit(3)
image = nib.as_closest_canonical(nib.load(args.i))
data = np.asarray(image.dataobj)
if os.environ.get("FAKE_NO_WHITE"):
    data = np.where(data > 110, data, 0)
labels = np.where(data > 110, 77, np.where(data > 50, 2, 0)).astype(np.int32)
nib.save(nib.Nifti1Image(labels, image.affine), args.o)
voxel_ml = float(np.prod(image.header.get_zooms()[:3])) / 1000
lesions = float((labels == 77).sum()) * voxel_ml
with open(args.json, "w", encoding="utf-8") as fh:
    json.dump({"lesoes_ml": lesions, "lesoes_rotuladas_ml": lesions, "focos": 2, "memoria_gb": 0.1}, fh)
print(f"lesões (WMH): {lesions:.2f} mL")
