"""Comprime em JPEG 2000 sem perda os arquivos DICOM de uma pasta, no lugar deles, como alguns PACS os mandam. Só para testes.

python engine/scripts/to_jpeg2000.py PASTA...   (precisa de pydicom, pylibjpeg e pylibjpeg-openjpeg)
"""
import sys
from pathlib import Path

import pydicom
from pydicom.errors import InvalidDicomError
from pydicom.uid import JPEG2000Lossless


def compress(folder: Path) -> int:
    count = 0
    for path in sorted(p for p in folder.rglob("*") if p.is_file()):
        try:
            image = pydicom.dcmread(path)
        except InvalidDicomError:
            continue
        if "PixelData" in image:
            image.compress(JPEG2000Lossless, encoding_plugin="pylibjpeg")
            image.save_as(path)
            count += 1
    return count


if __name__ == "__main__":
    for name in sys.argv[1:]:
        count = compress(Path(name))
        print(f"{name}: {count} imagens em JPEG 2000")
        if not count:
            sys.exit(f"nenhuma imagem em {name}")
