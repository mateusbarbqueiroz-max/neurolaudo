"""Volume das lesões de substância branca em um FLAIR. Uso em pesquisa, não validado para diagnóstico.

Passos:

1. WMH-SynthSeg do FreeSurfer 8.2 (Laso e colaboradores, 2024), na versão por fatias (wmh.py), em outro processo:
   lê o FLAIR, alinha, reamostra para 1 mm e devolve os rótulos e o volume das lesões (soma das probabilidades);
2. os rótulos de lesão voltam para a grade do FLAIR e só ficam os voxels com sinal de pelo menos SIGNAL_LIMIT vezes o
   da substância branca normal: sem isso a rede marca lesão demais (docs/LESOES-FLAIR.md). O volume sai dessa máscara;
3. histórico e comparação com o exame anterior do mesmo paciente, com os limites de repetição medidos no estudo;
4. página do relatório e mapa (lesões em vermelho sobre o FLAIR).

O que foi medido para chegar aos números de referência e de repetição está em docs/LESOES-FLAIR.md.
A rede e os pesos vêm do FreeSurfer 8.2 e não fazem parte deste repositório.
"""
from __future__ import annotations

import json
import os
import shlex
import sys
import time
from dataclasses import dataclass, field
from datetime import datetime, timezone
from pathlib import Path
from typing import Callable, Mapping

import nibabel as nib
import numpy as np

from neurolaudo.lesions import page
from neurolaudo.volumetry import history, report, volume
from neurolaudo.volumetry.pipeline import PipelineError, _run, _write_raw, engine_home

WMH_LABEL = 77
WHITE_LABELS = (2, 41)
# Escolhido nos exames de treino do desafio MICCAI WMH 2017 e conferido nos de teste (docs/LESOES-FLAIR.md).
SIGNAL_LIMIT = 1.3
# Um foco só conta se tiver o volume de uma esfera de 3 mm.
MIN_FOCUS_ML = 0.014
MODEL_FILE = "WMH-SynthSeg_v10_231110.pth"
CODE_FILES = ("utils.py", "unet3d/model.py")
SEGMENT_TIMEOUT_S = 60 * 60
MAX_VOXEL_MM = 1.5
PAGE_DPI = 150
METHOD = "WMH-SynthSeg (FreeSurfer 8.2), versão por fatias, com sinal mínimo de 1,3"
RECORD_VERSION = 1
HISTORY_SUBFOLDER = "lesoes"
# Variação que só a repetição do exame produz: (mínimo em mL, fração do maior dos dois volumes). Medida em 164 exames
# públicos de 20 voluntários saudáveis (docs/LESOES-FLAIR.md, 23/12/2026): cresce com o volume, por isso é proporcional.
# Cobre todos os 135 pares do mesmo aparelho e 97 % dos 295 pares de aparelhos diferentes.
REPEAT_SAME = (0.5, 0.40)
REPEAT_DIFFERENT = (1.0, 0.80)
# Baixo de propósito: um exame de 195 mL na marcação manual mediu 14,6 mL.
LARGE_LOAD_ML = 10.0
LARGE_LOAD_TEXT = "Com muita lesão, o método costuma marcar menos do que um especialista marcaria: o volume real pode ser maior."
HEALTHY_TEXT = ("Em 20 voluntários saudáveis de 19 a 50 anos (164 exames públicos, 8 aparelhos de 3 T), este "
                "método marcou de 0 a 6,3 mL (mediana 0,6 mL; 95 % até 3,3 mL). Não há referência por idade.")
# Os 110 exames de teste do desafio MICCAI WMH 2017 (acuracia-lesoes.yml, 23/12/2026; docs/LESOES-FLAIR.md).
ACCURACY_TEXT = ("Contra a marcação manual de especialistas em 110 exames públicos de teste, metade dos volumes errou menos de "
                 "2,8 mL e 74 % erraram até 5 mL. Acima de 15 mL o método costuma marcar a menos, às vezes muito. O contorno coincide só em parte "
                 "(Dice mediano 0,60).")
DISCLAIMER = report.DISCLAIMER

Progress = Callable[[float, str], None]


@dataclass(frozen=True)
class Tools:
    """Como chamar a segmentação das lesões."""

    command: tuple[str, ...]
    env: Mapping[str, str] = field(default_factory=dict)
    home: str = ""


def find_tools() -> Tools:
    """Localiza a rede. A variável NEUROLAUDO_WMH troca o comando inteiro (testes)."""
    custom = os.environ.get("NEUROLAUDO_WMH")
    if custom:
        return Tools(tuple(shlex.split(custom)))
    home = Path(os.environ.get("NEUROLAUDO_WMH_HOME") or engine_home() / "wmh")
    missing = [str(home / f) for f in (*CODE_FILES, MODEL_FILE) if not (home / f).is_file()]
    if missing:
        raise PipelineError("A medida das lesões no FLAIR não está instalada (rode o instalador da volumetria de novo). "
                            "Falta: " + "; ".join(missing))
    return Tools((sys.executable, "-m", "neurolaudo.lesions.wmh", "--codigo", str(home), "--modelo", str(home / MODEL_FILE)),
                 {}, str(home))


def br(value: float, decimals: int = 1) -> str:
    return report.br(value, decimals)


def to_input_grid(seg_image, image, labels=(WMH_LABEL,)) -> np.ndarray:
    """Máscara dos rótulos na grade do FLAIR: para cada voxel do FLAIR, o rótulo mais próximo da segmentação."""
    seg = np.asarray(seg_image.dataobj)
    to_seg = np.linalg.inv(seg_image.affine) @ image.affine
    columns, rows, slices = image.shape[:3]
    i, j = np.meshgrid(np.arange(columns), np.arange(rows), indexing="ij")
    out = np.zeros((columns, rows, slices), dtype=bool)
    limit = np.array(seg.shape[:3]) - 1
    for k in range(slices):
        points = to_seg[:3, :3] @ np.stack([i.ravel(), j.ravel(), np.full(i.size, k)]) + to_seg[:3, 3:4]
        index = np.rint(points).astype(np.int64)
        inside = np.all((index >= 0) & (index <= limit[:, None]), axis=0)
        values = np.zeros(i.size, dtype=bool)
        values[inside] = np.isin(seg[index[0, inside], index[1, inside], index[2, inside]], labels)
        out[:, :, k] = values.reshape(columns, rows)
    return out


def white_signal(seg_image, image) -> float | None:
    """Sinal mediano da substância branca normal (a que a própria rede rotulou) no FLAIR; None se não houver."""
    white = to_input_grid(seg_image, image, WHITE_LABELS)
    base = float(np.median(np.asarray(image.dataobj, dtype=np.float32)[white])) if white.any() else 0.0
    return base if base > 0 else None


def bright_lesions(seg_image, image, limit: float = SIGNAL_LIMIT) -> tuple[np.ndarray, bool]:
    """Lesões da rede com sinal de pelo menos `limit` vezes o da substância branca normal, na grade do FLAIR.

    O segundo valor diz se o limite pôde ser aplicado."""
    found, base = to_input_grid(seg_image, image), white_signal(seg_image, image)
    if base is None:
        return found, False
    return found & (np.asarray(image.dataobj, dtype=np.float32) >= limit * base), True


def measure_mask(mask: np.ndarray, image) -> tuple[float, int]:
    """Volume da máscara em mL e número de focos separados com pelo menos MIN_FOCUS_ML."""
    from scipy import ndimage

    voxel_ml = abs(float(np.linalg.det(image.affine[:3, :3]))) / 1000
    components, count = ndimage.label(mask, structure=np.ones((3, 3, 3)))
    sizes = np.bincount(components.ravel())[1:] * voxel_ml if count else np.zeros(0)
    return float(mask.sum()) * voxel_ml, int((sizes >= MIN_FOCUS_ML).sum())


def render_map(image_data: np.ndarray, mask: np.ndarray) -> np.ndarray:
    """Mapa na grade de entrada, como RGBA (cortes, linhas, colunas, 4): FLAIR em cinza, lesões em vermelho."""
    from neurolaudo.volumetry.overlay import to_gray

    gray = to_gray(image_data)
    columns, rows, slices = gray.shape
    out = np.empty((slices, rows, columns, 4), dtype=np.uint8)
    out[..., 3] = 255
    for k in range(slices):
        out[k, :, :, :3] = page.blend(gray[:, :, k].T, mask[:, :, k].T)
    return out


# MARK: histórico

def make_record(tracking: Mapping, image, lesions_ml: float, secret: bytes) -> dict | None:
    patient = str(tracking.get("id") or "").strip()
    exam = str(tracking.get("exame") or "").strip()
    when = str(tracking.get("data") or "").strip()
    if not patient or not exam or history._date(when) is None:
        return None
    acquisition = tracking.get("aquisicao") or {}
    sex = str(tracking.get("sexo") or "").strip().upper()[:1]
    age = tracking.get("idade")
    return {
        "versao": RECORD_VERSION, "metodo": METHOD,
        "paciente": history.scramble(secret, "paciente", patient), "exame": history.scramble(secret, "exame", exam),
        "data": when, "idade": None if age in (None, "") else float(age), "sexo": sex if sex in ("F", "M") else "all",
        "serie": str(tracking.get("serie") or ""),
        "aquisicao": {"voxels": [int(v) for v in image.shape[:3]],
                      "voxel_mm": [round(float(z), 3) for z in volume.voxel_sizes(image)],
                      "tr_ms": history._number(acquisition.get("tr")), "te_ms": history._number(acquisition.get("te"))},
        "lesoes_ml": round(float(lesions_ml), 3),
        "gravado_em": datetime.now(timezone.utc).isoformat(timespec="seconds"),
    }


def earlier_exams(folder: Path, record: Mapping) -> tuple[list[dict], list[str]]:
    """Exames anteriores do mesmo paciente medidos do mesmo jeito, do mais antigo ao mais recente."""
    found, mismatched, other_method = [], 0, 0
    for path in sorted(folder.glob(f"{record['paciente'][:24]}-*.json")):
        try:
            other = json.loads(path.read_text(encoding="utf-8"))
        except (OSError, ValueError):
            continue
        if other.get("paciente") != record["paciente"] or other.get("exame") == record["exame"]:
            continue
        if not str(other.get("data", "")) < record["data"] or not isinstance(other.get("lesoes_ml"), (int, float)):
            continue
        if other.get("metodo") != record["metodo"]:
            other_method += 1
            continue
        if not history._same_person(other, record):
            mismatched += 1
            continue
        found.append(other)
    found.sort(key=lambda r: r["data"])
    notes = []
    if mismatched:
        notes.append(f"{mismatched} exame(s) anterior(es) com o mesmo identificador, mas com idade ou sexo que não "
                     "fecham com este, ficaram fora da comparação.")
    if other_method:
        notes.append(f"{other_method} exame(s) anterior(es) medido(s) com outra versão do método ficaram fora da comparação.")
    return found, notes


def repeat_limit(larger_ml: float, same: bool) -> float:
    """Maior diferença, em mL, que a repetição do exame explica, dado o maior dos dois volumes."""
    floor, fraction = REPEAT_SAME if same else REPEAT_DIFFERENT
    return round(max(floor, fraction * larger_ml), 2)


def compare(prior: Mapping, current: Mapping) -> dict:
    """Diferença de volume entre dois exames, contra a variação que só a repetição do exame produz."""
    differences = history.acquisition_differences(prior, current)
    same = not differences
    volumes = float(prior["lesoes_ml"]), float(current["lesoes_ml"])
    limit = repeat_limit(max(volumes), same)
    change = volumes[1] - volumes[0]
    beyond = abs(change) > limit
    direction = "aumento" if change > 0 else "redução"
    interval = history.interval_text(prior["data"], current["data"])
    when = f"o exame de {history.date_text(prior['data'])} ({interval})"
    # Só faltam TR ou TE: não dá para dizer que é diferente, só que não dá para confirmar que é igual.
    unconfirmed = bool(differences) and all(d.endswith("desconhecido") for d in differences)
    scenario = ("mesmo aparelho e mesma aquisição" if same else "não dá para confirmar se a aquisição é a mesma" if unconfirmed
                else "aquisição diferente")
    verdict = (f"{direction} acima da variação esperada só pela repetição do exame (±{br(limit)} mL, {scenario})" if beyond
               else f"dentro da variação esperada só pela repetição do exame (±{br(limit)} mL, {scenario})")
    sentence = (f"Comparação com {when}: volume de lesões de {br(prior['lesoes_ml'])} para {br(current['lesoes_ml'])} mL "
                f"({history.signed(change)} mL), {verdict}.")
    notes = []
    if differences:
        reason = ("Não dá para confirmar que a aquisição foi a mesma" if unconfirmed else "A aquisição mudou entre os exames")
        notes.append(f"{reason} (" + "; ".join(differences) + "): vale o limite de aparelhos "
                     "diferentes, tão largo que só uma mudança muito grande aparece.")
    if not beyond and abs(change) > 0:
        notes.append("Uma lesão nova pequena (uma esfera de 1 cm tem cerca de 0,5 mL) fica dentro dessa variação: "
                     "o volume total não substitui a comparação lesão a lesão.")
    return {"anterior": {"data": prior["data"], "lesoes_ml": prior["lesoes_ml"]},
            "atual": {"data": current["data"], "lesoes_ml": current["lesoes_ml"]},
            "diferenca_ml": round(change, 2), "limite_ml": limit, "cenario": "mesmo_aparelho" if same else "aparelhos_diferentes",
            "alem_da_repeticao": beyond, "intervalo": interval, "frase": sentence, "avisos": notes}


# MARK: frases

def clinic_sentences(lesions_ml: float) -> dict[str, str]:
    value = br(lesions_ml)
    return {
        "dfstar": f"Lesões de substância branca no FLAIR: volume total estimado de {value} mL (WMH-SynthSeg; uso em "
                  "pesquisa, não validado para diagnóstico).",
        "sabin": "A análise volumétrica automatizada das lesões de substância branca no FLAIR (WMH-SynthSeg; uso em "
                 f"pesquisa, não validada para diagnóstico) estima volume total de {value} mL.",
    }


# MARK: exame

def run_exam(nifti_path: str, out_dir: str, header: report.ReportHeader | None = None, threads: int | None = None,
             tools: Tools | None = None, progress: Progress | None = None, series_notes=(),
             history_dir: str | None = None, tracking: Mapping | None = None) -> dict:
    """Mede as lesões de um FLAIR e grava os resultados em `out_dir`. Devolve o conteúdo de resultado.json.

    `history_dir` e `tracking` como na volumetria (volumetry/pipeline.py): o histórico das lesões fica na subpasta
    "lesoes", com a mesma chave que embaralha os identificadores.
    """
    say = progress or (lambda fraction, message: None)
    started = time.monotonic()
    header = header or report.ReportHeader()
    tools = tools or find_tools()
    threads = threads or max(1, min(os.cpu_count() or 1, 8))
    out = Path(out_dir)
    work = out / "trabalho"
    work.mkdir(parents=True, exist_ok=True)

    say(0.02, "Lendo o volume")
    try:
        image = volume.load_image(nifti_path)
    except volume.VolumeError as error:
        raise PipelineError(str(error)) from error
    zooms = volume.voxel_sizes(image)
    source, seg_path, json_path = work / "flair.nii.gz", work / "lesoes.nii.gz", work / "lesoes.json"
    nib.save(image, str(source))

    say(0.05, "Marcando as lesões (alguns minutos)")
    segment_started = time.monotonic()
    command = [*tools.command, "--i", str(source), "--o", str(seg_path), "--json", str(json_path), "--threads", str(threads)]
    _run(command, tools.env, work / "registro-lesoes.txt", "A marcação das lesões (WMH-SynthSeg)", SEGMENT_TIMEOUT_S)
    for needed, what in ((seg_path, "o mapa das lesões"), (json_path, "o volume das lesões")):
        if not needed.is_file():
            raise PipelineError(f"A marcação das lesões terminou sem gravar {what}.")
    measured = json.loads(json_path.read_text(encoding="utf-8"))
    segment_seconds = time.monotonic() - segment_started

    say(0.85, "Levando o mapa para a série")
    mask, limited = bright_lesions(nib.load(str(seg_path)), image)
    lesions_ml, foci = measure_mask(mask, image)

    notes = list(series_notes)
    if max(zooms) > MAX_VOXEL_MM:
        notes.append(f"Série com voxel de {br(max(zooms))} mm na maior dimensão: a referência e os limites de repetição "
                     "foram medidos em FLAIR 3D de cerca de 1 mm.")
    if not limited:
        notes.append("A rede não achou substância branca normal nesta série para servir de comparação: o volume pode estar "
                     "bem acima do real. Confira o mapa antes de usar o número.")
    if lesions_ml > LARGE_LOAD_ML:
        notes.append(LARGE_LOAD_TEXT)

    comparison, history_notes = None, []
    if history_dir:
        say(0.88, "Procurando exame anterior")
        try:
            base = Path(history_dir)
            record = make_record(tracking or {}, image, lesions_ml, history.load_secret(base))
            if record is None:
                history_notes.append("Sem identificador do paciente, do exame ou data: este exame não entra no histórico "
                                     "e não é comparado com exames anteriores.")
            else:
                folder = base / HISTORY_SUBFOLDER
                folder.mkdir(parents=True, exist_ok=True)
                earlier, history_notes = earlier_exams(folder, record)
                if earlier:
                    comparison = compare(earlier[-1], record)
                    comparison["avisos"] = history_notes + comparison["avisos"]
                history.save(folder, record)
        except (OSError, ValueError, KeyError) as error:
            history_notes.append(f"Histórico de exames indisponível ({error}): sem comparação com exame anterior.")
    warnings = notes + (comparison["avisos"] if comparison else history_notes)

    say(0.90, "Montando o relatório")
    summary = [f"Volume das lesões de substância branca: {br(lesions_ml)} mL, em {foci} foco(s) separado(s)."]
    sentences = clinic_sentences(lesions_ml)
    if comparison:
        summary.append(comparison["frase"])
        sentences = {k: v + " " + comparison["frase"] for k, v in sentences.items()}
    fig = page.build_figure(image, mask, lesions_ml, foci, header, comparison, warnings,
                            healthy=HEALTHY_TEXT, accuracy=ACCURACY_TEXT, same=REPEAT_SAME, different=REPEAT_DIFFERENT)
    try:
        report.save_figures_pdf(str(out / "relatorio.pdf"), [fig])
        fig.savefig(str(out / "relatorio.png"), format="png", dpi=PAGE_DPI, facecolor=fig.get_facecolor())
        rgba = report.figure_rgba(fig, PAGE_DPI)
        _write_raw(out / "pagina-1.rgba", rgba)
        pages = [{"arquivo": "pagina-1.rgba", "largura": int(rgba.shape[1]), "altura": int(rgba.shape[0])}]
    finally:
        report.plt.close(fig)

    say(0.95, "Gravando o mapa")
    color_map = render_map(np.asarray(image.dataobj), mask)
    _write_raw(out / "mapa.rgba", color_map)

    result = {
        "metodo": METHOD, "aviso": DISCLAIMER,
        "lesoes_ml": round(lesions_ml, 2), "rede_sem_limite_ml": measured.get("lesoes_ml"), "focos": foci,
        "resumo": summary, "frase_laudo": sentences["dfstar"], "frase_laudo_clinicas": sentences,
        "avisos": warnings, "comparacao": comparison,
        "entrada": {"voxels": [int(v) for v in image.shape[:3]], "voxel_mm": [round(z, 3) for z in zooms],
                    "orientacao": volume.orientation(image)},
        "paginas": pages,
        "mapa": {"arquivo": "mapa.rgba", "cortes": int(color_map.shape[0]), "linhas": int(color_map.shape[1]),
                 "colunas": int(color_map.shape[2])},
        "arquivos": {"pdf": "relatorio.pdf", "relatorio": "relatorio.png"},
        "tempos_s": {"segmentacao": round(segment_seconds, 1), "total": round(time.monotonic() - started, 1)},
        "memoria_gb": measured.get("memoria_gb"), "nucleos": threads,
    }
    with open(out / "resultado.json", "w", encoding="utf-8") as fh:
        json.dump(result, fh, ensure_ascii=False, indent=1)
    say(1.0, "Pronto")
    return result
