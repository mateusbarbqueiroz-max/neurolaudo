"""Página do relatório das lesões no FLAIR (A4 em pé): o número, a referência, a comparação e oito cortes axiais."""
from __future__ import annotations

from typing import Mapping, Sequence

import nibabel as nib
import numpy as np
from matplotlib import patheffects

from neurolaudo.volumetry import history
from neurolaudo.volumetry.overlay import _display, to_gray
from neurolaudo.volumetry.report import (ALERT, DISCLAIMER, INK, INK_SECONDARY, SURFACE, ReportHeader, br,
                                         draw_page_title, plt, wrap, write_line)

RED = np.array([230.0, 30.0, 30.0], dtype=np.float32)
ALPHA = 0.65


def blend(gray: np.ndarray, mask: np.ndarray) -> np.ndarray:
    """Cinza com as lesões em vermelho. Devolve RGB uint8, com um eixo a mais no fim."""
    rgb = np.repeat(gray[..., None].astype(np.float32), 3, axis=-1)
    rgb[mask] = rgb[mask] * (1.0 - ALPHA) + RED * ALPHA
    return np.clip(rgb + 0.5, 0, 255).astype(np.uint8)


def axial_slices(mask: np.ndarray, gray: np.ndarray, count: int = 8) -> list[int]:
    """Oito cortes axiais (volume em RAS) entre 30 % e 85 % da altura da cabeça, onde ficam as lesões de substância branca."""
    slices = mask.shape[2]
    body = np.flatnonzero((gray > 40).any(axis=(0, 1)))
    low, high = (int(body[0]), int(body[-1])) if body.size else (0, slices - 1)
    low, high = low + int(0.30 * (high - low)), low + int(0.85 * (high - low))
    return sorted({int(round(low + (high - low) * i / (count - 1))) for i in range(count)})


def _wrap(text: str, width: int = 105) -> str:
    return "\n".join(wrap(text, width))


def build_figure(image, mask: np.ndarray, lesions_ml: float, foci: int, header: ReportHeader,
                 comparison: Mapping | None, warnings: Sequence[str], healthy: str, accuracy: str, same: tuple[float, float], different: tuple[float, float]):
    fig = plt.figure(figsize=(8.27, 11.69), facecolor=SURFACE)
    left, right = 0.08, 0.92
    draw_page_title(fig, "Lesões de substância branca no FLAIR", left, right)
    write_line(fig, left, 0.925, [header.patient_name, f"ID {header.patient_id}" if header.patient_id else ""], right, 9.5, INK)
    write_line(fig, left, 0.907, [f"Exame de {history.date_text(header.exam_date)}" if header.exam_date else "",
                                  f"série {header.series}" if header.series else ""], right, 8.5, INK_SECONDARY, shorten=header.series or "")

    fig.text(left, 0.881, f"{br(lesions_ml)} mL", fontsize=26, fontweight="bold", color=INK, va="top")
    fig.text(left, 0.845, f"volume total das lesões, em {foci} foco(s) separado(s)  ·  WMH-SynthSeg (FreeSurfer 8.2), sinal mínimo de 1,3",
             fontsize=9, color=INK_SECONDARY, va="top")

    y = 0.813
    blocks = [("Acurácia", accuracy), ("Referência", healthy),
              ("Repetição do exame", f"Só por repetir o exame, o volume pode mudar até {same[1]:.0%} no mesmo aparelho "
                                     f"(ou {br(same[0])} mL, se for mais) e até {different[1]:.0%} entre aparelhos (ou "
                                     f"{br(different[0])} mL). Uma lesão nova pequena (uma esfera de 1 cm tem cerca de "
                                     "0,5 mL) pode ficar dentro dessa variação.".replace("%", " %"))]
    if comparison:
        blocks.append(("Comparação com o exame anterior", comparison["frase"]))
    for title, text in blocks:
        fig.text(left, y, title, fontsize=9.5, fontweight="bold", color=INK, va="top")
        wrapped = _wrap(text)
        fig.text(left, y - 0.018, wrapped, fontsize=8.5, color=INK_SECONDARY, va="top", linespacing=1.4)
        y -= 0.03 + 0.0145 * (wrapped.count("\n") + 1)
    if warnings:
        fig.text(left, y, "Avisos", fontsize=9.5, fontweight="bold", color=ALERT, va="top")
        wrapped = "\n".join(_wrap("• " + w) for w in warnings)
        fig.text(left, y - 0.018, wrapped, fontsize=8.5, color=INK, va="top", linespacing=1.4)
        y -= 0.03 + 0.0145 * (wrapped.count("\n") + 1)

    canonical = nib.as_closest_canonical(image)
    canonical_mask = np.asarray(nib.as_closest_canonical(nib.Nifti1Image(mask.astype(np.uint8), image.affine)).dataobj) > 0
    gray = to_gray(np.asarray(canonical.dataobj))
    # Só a cabeça, com uma pequena margem: o que passa do fundo da imagem.
    head = np.argwhere(gray > 20)
    if head.size:
        low = np.maximum(head.min(0) - 4, 0)
        high = np.minimum(head.max(0) + 5, gray.shape)
        bounds = tuple(slice(int(a), int(b)) for a, b in zip(low, high))
        gray, canonical_mask = gray[bounds], canonical_mask[bounds]
    dx, dy = (float(z) for z in canonical.header.get_zooms()[:2])
    top = min(y - 0.01, 0.62)
    grid = fig.add_gridspec(2, 4, left=left, right=right, top=top, bottom=0.10, wspace=0.04, hspace=0.06)
    outlined = [patheffects.withStroke(linewidth=2.0, foreground="black")]
    for n, k in enumerate(axial_slices(canonical_mask, gray)):
        ax = fig.add_subplot(grid[n // 4, n % 4])
        ax.imshow(blend(_display(gray[:, :, k]), _display(canonical_mask[:, :, k])), aspect=dy / dx, interpolation="nearest")
        ax.set_xticks([])
        ax.set_yticks([])
        for spine in ax.spines.values():
            spine.set_visible(False)
        ax.text(0.03, 0.5, "D", transform=ax.transAxes, color="white", fontsize=9, fontweight="bold", va="center",
                path_effects=outlined)
        ax.text(0.97, 0.5, "E", transform=ax.transAxes, color="white", fontsize=9, fontweight="bold", va="center",
                ha="right", path_effects=outlined)
    fig.text(left, 0.085, _wrap("Em vermelho, o que o método contou como lesão. Axial na convenção radiológica (D = direita "
                                "do paciente, à esquerda da imagem). Confira no mapa gravado no exame, corte a corte.", 125),
             fontsize=7.5, color=INK_SECONDARY, va="top", linespacing=1.4)
    fig.text(left, 0.045, DISCLAIMER, fontsize=7.5, color=INK, va="top", fontweight="bold")
    return fig
