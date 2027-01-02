"""Nada sai da folha: nomes compridos de paciente e de série, comuns aqui, cabem em todas as páginas."""
import pytest

from neurolaudo.lesions import pipeline as lesion_pipeline
from neurolaudo.volumetry import pipeline, report
from neurolaudo.volumetry.report import ReportHeader
from test_lesions import add_ball, fake_wmh  # noqa: F401  (fake_wmh é usado como fixture)
from test_pipeline import fake_tools, make_t1  # noqa: F401  (fake_tools é usado como fixture)

NAME, ID = "MARIA APARECIDA DE FATIMA OLIVEIRA DOS SANTOS DE ALBUQUERQUE CAVALCANTI", "000012345678901"
LONG = ReportHeader(patient_name=NAME, patient_id=ID, exam_date="20261110",
                    series="t1_mprage_sag_p2_iso_1mm_reconstrucao_volumetrica_sem_contraste")


def outside(fig):
    """Os textos fora das margens: os da página e das tabelas, além de 8 % de cada lado; os números dos gráficos, além de 3,5 %."""
    fig.canvas.draw()
    renderer, width = fig.canvas.get_renderer(), fig.bbox.width
    inner = set(fig.texts) | {text for ax in fig.axes for text in ax.texts}
    found = []
    for text in fig.findobj(lambda item: hasattr(item, "get_window_extent") and hasattr(item, "get_text")):
        if not text.get_visible() or not text.get_text().strip():
            continue
        margin = 0.0775 if text in inner else 0.035
        box = text.get_window_extent(renderer)
        if box.x0 / width < margin or box.x1 / width > 1 - margin:
            found.append((round(float(box.x0 / width), 3), round(float(box.x1 / width), 3), text.get_text()[:60]))
    return found


def overlapping(fig):
    """As linhas de texto da página escritas uma por cima da outra."""
    renderer = fig.canvas.get_renderer()
    boxes = [(t.get_window_extent(renderer), t.get_text()[:60]) for t in fig.texts if t.get_visible() and t.get_text().strip()]
    return [(a, b) for i, (box, a) in enumerate(boxes) for other, b in boxes[i + 1:]
            if min(box.x1, other.x1) - max(box.x0, other.x0) > 1 and min(box.y1, other.y1) - max(box.y0, other.y0) > 1]


@pytest.fixture()
def pages(monkeypatch):
    """As páginas de cada relatório: o que sai da folha ou se sobrepõe, e tudo o que está escrito nelas."""
    seen = []
    monkeypatch.setattr(report, "save_figures_pdf", lambda _, figures: seen.extend(
        (outside(fig) + overlapping(fig), "\n".join(t.get_text() for t in fig.texts)) for fig in figures))
    return seen


def test_volumetry_pages(fake_tools, pages, tmp_path):
    t1, folder = tmp_path / "t1.nii", tmp_path / "historico"
    make_t1(t1)
    for name, date, age in (("um", "20250310", 70.0), ("dois", "20261110", 71.7)):
        pipeline.run_exam(str(t1), str(tmp_path / name), age=age, sex="F", header=LONG, history_dir=str(folder),
                          tracking={"id": "P1", "exame": name, "data": date, "serie": LONG.series, "aquisicao": {"tr": 2300}})
    assert len(pages) == 5      # relatório e conferência; depois, relatório, comparação e conferência
    assert [beyond for beyond, _ in pages] == [[]] * 5
    # A letra diminui, mas quem é o paciente nunca é cortado; o nome da série, que pode ser, termina em reticências.
    assert all(NAME in text and ID in text for _, text in pages)
    assert "…" in pages[3][1] and "intervalo de 1 ano e 8 meses" in pages[3][1]


def test_lesion_page(fake_wmh, pages, tmp_path):
    flair, folder = tmp_path / "flair.nii", tmp_path / "historico"
    make_t1(flair)
    for name, date in (("um", "20250310"), ("dois", "20261116")):
        lesion_pipeline.run_exam(str(flair), str(tmp_path / name), header=LONG, history_dir=str(folder),
                                 tracking={"id": "P1", "sexo": "F", "exame": name, "data": date, "idade": 60.0, "aquisicao": {"tr": 5000}})
        add_ball(flair, (40, 52, 28), 11, 200.0)
    assert len(pages) == 2 and [beyond for beyond, _ in pages] == [[], []]
    assert all(NAME in text and ID in text and LONG.series in text for _, text in pages)


def test_short_names_keep_the_usual_size():
    fig = report.plt.figure(figsize=(8.27, 11.69))
    try:
        line = report.write_line(fig, 0.08, 0.9, ["FANTOMA", "ID 1"], 0.92, 9.5, report.INK)
        assert line.get_text() == "FANTOMA · ID 1" and line.get_fontsize() == 9.5
    finally:
        report.plt.close(fig)


def test_a_number_stays_with_its_unit():
    assert report.wrap("pode mudar até 80 % entre aparelhos", 17) == ["pode mudar até", "80\u00a0% entre", "aparelhos"]
    assert report.wrap("cerca de 0,5 mL", 12) == ["cerca de", "0,5\u00a0mL"]
