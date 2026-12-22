"""Atalho para neurolaudo/lesions/wmh.py (o estudo e os fluxos do GitHub chamam este caminho)."""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from neurolaudo.lesions.wmh import main  # noqa: E402

if __name__ == "__main__":
    sys.exit(main())
