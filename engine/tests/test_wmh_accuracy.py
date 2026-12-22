"""Contas da comparação com a marcação manual, em volumes pequenos com resposta conhecida."""
import importlib.util
from pathlib import Path

import numpy as np
import pytest

pytest.importorskip("scipy")
spec = importlib.util.spec_from_file_location("wmh_accuracy", Path(__file__).resolve().parents[1] / "scripts" / "wmh_accuracy.py")
acc = importlib.util.module_from_spec(spec)
spec.loader.exec_module(acc)


def test_agreement_counts_volume_overlap_and_foci_and_ignores_other_pathology():
    manual = np.zeros((20, 20, 20), int)
    manual[2:4, 2:4, 2:4] = 1        # 8 voxels, achado pela metade
    manual[10:12, 10:12, 10:12] = 1  # 8 voxels, perdido
    manual[15:18, 15:18, 15:18] = 2  # outra patologia: fora da conta
    found = np.zeros_like(manual, bool)
    found[2:4, 2:4, 2] = True        # 4 certos
    found[15:18, 15:18, 15:18] = True
    found[6, 6, 6] = True            # falso
    r = acc.agreement(found, manual, 0.02)
    assert r["manual_ml"] == pytest.approx(0.32) and r["rede_ml"] == pytest.approx(0.10)
    assert r["dice"] == pytest.approx(2 * 4 / (16 + 5))
    assert r["sensibilidade_voxel"] == pytest.approx(4 / 16) and r["precisao_voxel"] == pytest.approx(4 / 5)
    assert (r["focos_manual"], r["focos_manual_achados"], r["focos_rede"], r["focos_rede_certos"]) == (2, 1, 2, 1)
    assert (r["focos_grandes"], r["focos_grandes_achados"]) == (2, 1)


def test_exams_pairs_flair_manual_and_other_observers():
    def item(folder, name, number):
        return {"directoryLabel": folder, "dataFile": {"filename": name, "id": number}}
    record = {"data": {"latestVersion": {"files": [
        item("training/Utrecht/0/orig", "FLAIR.nii.gz", 1), item("training/Utrecht/0/pre", "FLAIR.nii.gz", 2),
        item("training/Utrecht/0", "wmh.nii.gz", 3), item("test/Utrecht/9/orig", "FLAIR.nii.gz", 4),
        item("additional_annotations/observer_o3/training/Utrecht/0", "result.nii.gz", 5)]}}}
    assert acc.exams(record) == {"training/Utrecht/0": {"flair": 1, "manual": 3, "observer_o3": 5}}
    assert acc.scanner("test/Amsterdam/GE3T/101") == "Amsterdam/GE3T"


def test_best_shift_finds_a_displaced_mask():
    manual = np.zeros((20, 20, 8), int)
    manual[5:9, 5:8, 3:5] = 1
    r = acc.best_shift(np.roll(manual == 1, (2, -1, 1), axis=(0, 1, 2)), manual)
    assert r["voxels"] == [-2, 1, -1] and r["dice"] == 1.0
    assert acc.best_shift(manual == 1, manual)["voxels"] == [0, 0, 0]


def test_signal_threshold_drops_faint_voxels():
    image = np.full((10, 10, 10), 100.0)
    manual = np.zeros((10, 10, 10), int)
    manual[2:4, 2:4, 2:4] = 1
    image[manual == 1] = 180
    found = manual == 1
    found[7, 7, :8] = True
    image[7, 7, :8] = 120
    r = acc.signal_thresholds(image, np.ones_like(found), found, manual, 0.01)
    assert r["0.0"] == [0.16, pytest.approx(2 * 8 / 24)]
    assert r["1.5"] == [0.08, 1.0] and r["1.9"] == [0.0, 0.0]


def test_threshold_is_chosen_on_training_exams_only():
    def row(name, manual, plain, limited):
        limits = {str(t): [plain, 0.3] for t in acc.THRESHOLDS}
        limits["1.5"] = limited
        return {"exame": name, "manual_ml": manual, "limites": limits}
    rows = [row(f"training/U/{i}", 2 + i, 12 + i, [2 + i, 0.8]) for i in range(4)] + \
           [row(f"test/U/{i}", 2 + i, 12 + i, [3 + i, 0.7]) for i in range(4)]
    t = acc.threshold_table(rows)
    assert t["escolhido"] == "1.5"
    assert t["teste_com_limite"]["erro_absoluto_mediano_ml"] == 1 and t["teste_sem_limite"]["erro_absoluto_mediano_ml"] == 10


def test_measure_runs_end_to_end_with_a_relative_keep_folder_and_reuses_it(tmp_path, monkeypatch):
    import argparse
    import json
    import shutil
    import types

    import nibabel as nib

    truth = np.zeros((20, 20, 10), np.int16)
    truth[4:8, 4:8, 4:6] = 1
    flair = np.where(truth == 1, 200, 100).astype(np.float32)
    sources = {1: flair, 2: truth, 3: truth}
    for number, data in sources.items():
        nib.save(nib.Nifti1Image(data, np.eye(4)), str(tmp_path / f"{number}.nii.gz"))
    calls = []

    def fake_fetch(number, path):
        if not path.exists():
            shutil.copy(tmp_path / f"{number}.nii.gz", path)
        return path

    def fake_run(command, cwd, **_):
        value = lambda name: Path(cwd) / command[command.index(name) + 1]  # noqa: E731  como o processo as vê
        assert value("--i").exists()
        calls.append(command)
        nib.save(nib.Nifti1Image(np.where(truth == 1, 77, 2).astype(np.int32), np.eye(4)), str(value("--o")))
        value("--json").write_text(json.dumps({"lesoes_ml": 0.03}))
        return types.SimpleNamespace(returncode=0, stdout="", stderr="")

    monkeypatch.setattr(acc, "fetch", fake_fetch)
    monkeypatch.setattr(acc.subprocess, "run", fake_run)
    monkeypatch.chdir(tmp_path)
    def item(folder, name, number):
        return {"directoryLabel": folder, "dataFile": {"filename": name, "id": number}}
    (tmp_path / "ficha.json").write_text(json.dumps({"data": {"latestVersion": {"files": [
        item("training/Utrecht/0/orig", "FLAIR.nii.gz", 1), item("training/Utrecht/0", "wmh.nii.gz", 2),
        item("additional_annotations/observer_o3/training/Utrecht/0", "result.nii.gz", 3)]}}}))
    args = argparse.Namespace(ficha="ficha.json", parte=0, partes=1, limite=0, guardar="guardado", codigo="/x", modelo="/x/m",
                              saida="linhas.json")
    assert acc.measure(args) == 0 and acc.measure(args) == 0
    assert len(calls) == 1
    row = json.loads((tmp_path / "linhas.json").read_text())[0]
    assert row["dice"] == 1.0 and row["observer_o3"]["dice"] == 1.0 and row["limites"]["1.5"][1] == 1.0
