"""Lesões no FLAIR de ponta a ponta com uma rede de mentira. Confere o encanamento, não a segmentação."""
import json
import os
import sys

import nibabel as nib
import numpy as np
import pytest

from neurolaudo.lesions import cli, pipeline
from neurolaudo.volumetry.report import ReportHeader
from test_pipeline import make_t1

FAKE = os.path.join(os.path.dirname(__file__), "fakes", "fake_wmh.py")


@pytest.fixture()
def fake_wmh(monkeypatch):
    monkeypatch.setenv("NEUROLAUDO_WMH", f"{sys.executable} {FAKE}")


def test_exam_measures_maps_and_writes_sentences(fake_wmh, tmp_path):
    flair, out = tmp_path / "flair.nii", tmp_path / "saida"
    _, data = make_t1(flair)
    result = pipeline.run_exam(str(flair), str(out), header=ReportHeader(patient_name="Fantoma"))
    expected_ml = (data > 150).sum() / 1000
    assert result["lesoes_ml"] == pytest.approx(expected_ml, abs=0.01)
    assert result["frase_laudo_clinicas"]["dfstar"].startswith("Lesões de substância branca no FLAIR: volume total estimado de ")
    assert "uso em pesquisa" in result["frase_laudo_clinicas"]["sabin"]
    assert result["frase_laudo"] == result["frase_laudo_clinicas"]["dfstar"]
    assert result["entrada"]["orientacao"] == "PIL"
    # O mapa volta para a grade do FLAIR: vermelho exatamente onde estão as "lesões".
    m = result["mapa"]
    rgba = np.fromfile(out / m["arquivo"], dtype=np.uint8).reshape(m["cortes"], m["linhas"], m["colunas"], 4)
    red = rgba[..., 0].astype(int) > rgba[..., 1].astype(int) + 60
    lesion = np.transpose(data > 150, (2, 1, 0))
    assert red.sum() == lesion.sum() and (red == lesion).all()
    page = result["paginas"][0]
    assert os.path.getsize(out / page["arquivo"]) == page["largura"] * page["altura"] * 4
    assert (out / "relatorio.pdf").is_file()


def add_ball(path, centre, radius, value):
    """Acrescenta uma bola de sinal `value` ao FLAIR de mentira; devolve quantos voxels ela tem."""
    image = nib.load(str(path))
    data = np.asarray(image.dataobj).copy()
    grid = np.meshgrid(*[np.arange(n) for n in data.shape], indexing="ij")
    ball = sum((g - c) ** 2 for g, c in zip(grid, centre)) <= radius ** 2
    data[ball] = value
    nib.save(nib.Nifti1Image(data, image.affine), str(path))
    return int(ball.sum())


def test_faint_marks_of_the_network_do_not_count(fake_wmh, tmp_path):
    flair = tmp_path / "flair.nii"
    _, data = make_t1(flair)
    faint = add_ball(flair, (40, 52, 28), 3, 120.0)      # 1,2 vez a substância branca: a rede marca, o limite tira
    result = pipeline.run_exam(str(flair), str(tmp_path / "s"))
    bright = (data > 150).sum() / 1000
    assert result["rede_sem_limite_ml"] == pytest.approx(bright + faint / 1000, abs=0.01)
    assert result["lesoes_ml"] == pytest.approx(bright, abs=0.01) and result["focos"] == 2


def test_without_normal_white_matter_the_limit_is_skipped_with_a_warning(fake_wmh, tmp_path, monkeypatch):
    monkeypatch.setenv("FAKE_NO_WHITE", "1")
    flair = tmp_path / "flair.nii"
    _, data = make_t1(flair)
    result = pipeline.run_exam(str(flair), str(tmp_path / "s"))
    assert result["lesoes_ml"] == pytest.approx((data > 150).sum() / 1000, abs=0.01)
    assert any("não achou substância branca normal" in n for n in result["avisos"])


def test_volume_uses_the_voxel_size_and_tiny_foci_are_not_counted():
    mask = np.zeros((20, 20, 20), dtype=bool)
    mask[2:5, 2:5, 2:5] = True      # 27 voxels
    mask[10, 10, 10] = True         # 1 voxel: entra no volume, não na contagem de focos
    image = nib.Nifti1Image(np.zeros(mask.shape, dtype=np.float32), np.diag([1.0, 1.0, 3.0, 1.0]))
    assert pipeline.measure_mask(mask, image) == (pytest.approx(0.084), 1)
    assert pipeline.measure_mask(np.zeros_like(mask), image) == (0.0, 0)


def test_second_exam_is_compared_with_the_first(fake_wmh, tmp_path):
    flair = tmp_path / "flair.nii"
    make_t1(flair)
    folder = tmp_path / "historico"
    base = {"id": "P1", "sexo": "F", "aquisicao": {"tr": 5000, "te": 390}}
    first = pipeline.run_exam(str(flair), str(tmp_path / "a"), history_dir=str(folder),
                              tracking={**base, "exame": "1.2.3", "data": "20250310", "idade": 60.0})
    assert first["comparacao"] is None
    add_ball(flair, (40, 52, 28), 11, 200.0)    # bem mais lesão no segundo exame
    second = pipeline.run_exam(str(flair), str(tmp_path / "b"), history_dir=str(folder),
                               tracking={**base, "exame": "1.2.4", "data": "20261116", "idade": 61.7})
    comparison = second["comparacao"]
    assert comparison["cenario"] == "mesmo_aparelho" and comparison["limite_ml"] == pytest.approx(0.4 * second["lesoes_ml"], abs=0.02)
    assert comparison["alem_da_repeticao"] is True
    assert "acima da variação esperada só pela repetição do exame (±" in second["frase_laudo_clinicas"]["sabin"]
    assert second["frase_laudo_clinicas"]["dfstar"].count("Comparação com o exame de 10/03/2025") == 1
    # Nada que identifique o paciente fica no histórico.
    for path in (folder / "lesoes").glob("*.json"):
        text = path.read_text(encoding="utf-8")
        assert "P1" not in text and "1.2.3" not in text


def test_small_change_or_other_acquisition_stays_within_repetition(tmp_path):
    prior = {"data": "20250310", "lesoes_ml": 8.0, "aquisicao": {"voxel_mm": [1, 1, 1], "tr_ms": 5000, "te_ms": 390}}
    current = {"data": "20260310", "lesoes_ml": 11.0, "aquisicao": {"voxel_mm": [1, 1, 1], "tr_ms": 4800, "te_ms": 390}}
    comparison = pipeline.compare(prior, current)
    assert comparison["limite_ml"] == 8.8 and comparison["alem_da_repeticao"] is False
    assert "dentro da variação esperada" in comparison["frase"] and "+3,0 mL" in comparison["frase"]
    assert any("A aquisição mudou" in n for n in comparison["avisos"])


def test_unknown_tr_is_not_reported_as_a_changed_acquisition():
    exam = {"lesoes_ml": 8.0, "aquisicao": {"voxel_mm": [1, 1, 1], "tr_ms": None, "te_ms": None}}
    comparison = pipeline.compare({**exam, "data": "20250310"}, {**exam, "data": "20260310"})
    assert comparison["limite_ml"] == 6.4 and "não dá para confirmar" in comparison["frase"]
    assert not any("mudou" in n for n in comparison["avisos"])


def test_repeat_limit_grows_with_the_volume():
    assert pipeline.repeat_limit(0.3, True) == 0.5 and pipeline.repeat_limit(20.0, True) == 8.0
    assert pipeline.repeat_limit(0.3, False) == 1.0 and pipeline.repeat_limit(20.0, False) == 16.0


def test_missing_network_is_explained(tmp_path, monkeypatch):
    monkeypatch.delenv("NEUROLAUDO_WMH", raising=False)
    monkeypatch.setenv("NEUROLAUDO_WMH_HOME", str(tmp_path / "nada"))
    with pytest.raises(pipeline.PipelineError, match="não está instalada"):
        pipeline.find_tools()


def test_cli_reports_failure_of_the_network(fake_wmh, tmp_path, monkeypatch, capsys):
    flair = tmp_path / "flair.nii"
    make_t1(flair)
    monkeypatch.setenv("FAKE_FAIL", "1")
    code = cli.main(["exame", "--nifti", str(flair), "--saida", str(tmp_path / "s")])
    assert code == 1
    assert "A marcação das lesões (WMH-SynthSeg) falhou" in capsys.readouterr().err


def test_cli_writes_progress_and_result(fake_wmh, tmp_path):
    flair, header = tmp_path / "flair.nii", tmp_path / "c.json"
    make_t1(flair)
    header.write_text(json.dumps({"nome": "Fantoma", "serie": "FLAIR 3D", "avisos": ["aviso da série"]}), encoding="utf-8")
    progress = tmp_path / "andamento.txt"
    assert cli.main(["exame", "--nifti", str(flair), "--saida", str(tmp_path / "s"), "--cabecalho", str(header),
                     "--progresso", str(progress)]) == 0
    assert progress.read_text(encoding="utf-8").startswith("1.00\tPronto")
    result = json.loads((tmp_path / "s" / "resultado.json").read_text(encoding="utf-8"))
    assert result["avisos"][0] == "aviso da série"
