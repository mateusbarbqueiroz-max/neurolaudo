"""Linha de comando das lesões no FLAIR. Uso em pesquisa, não validado para diagnóstico.

    exame      mede as lesões de um FLAIR em NIfTI e grava relatório, mapa e resultado.json
    verificar  diz se a rede está instalada

    python -m neurolaudo.lesions.cli exame --nifti flair.nii --saida pasta [--cabecalho c.json] [--historico pasta]
"""
from __future__ import annotations

import argparse
import os
import signal
import sys

from neurolaudo.volumetry.cli import _header_and_subject, _read_header_file, _stop


def run_exam_command(args: argparse.Namespace) -> int:
    from neurolaudo.lesions.pipeline import DISCLAIMER, run_exam

    data = _read_header_file(args)
    header, _age, _sex = _header_and_subject(args, data)

    def progress(fraction: float, message: str) -> None:
        print(f"PROGRESSO {fraction:.2f} {message}", flush=True)
        if args.progresso:   # o mesmo formato da volumetria, que o complemento lê
            temporary = args.progresso + ".novo"
            with open(temporary, "w", encoding="utf-8") as fh:
                fh.write(f"{fraction:.2f}\t{message}\n")
            os.replace(temporary, args.progresso)

    result = run_exam(args.nifti, args.saida, header=header, threads=args.nucleos, progress=progress,
                      series_notes=[str(n) for n in data.get("avisos", [])], history_dir=args.historico, tracking=data)
    for line in result["resumo"]:
        print(line)
    for warning in result["avisos"]:
        print(f"Aviso: {warning}")
    print(DISCLAIMER)
    return 0


def run_check_command(args: argparse.Namespace) -> int:
    from neurolaudo.lesions.pipeline import find_tools

    tools = find_tools()
    print(f"Rede das lesões encontrada{' em ' + tools.home if tools.home else ''}.")
    return 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(prog="neurolaudo-lesoes", description="Volume das lesões de substância branca no FLAIR.")
    commands = parser.add_subparsers(dest="comando", required=True)
    exam = commands.add_parser("exame", help="mede as lesões de um FLAIR em NIfTI")
    exam.add_argument("--nifti", required=True, help="FLAIR (.nii ou .nii.gz)")
    exam.add_argument("--saida", required=True, help="pasta de saída")
    exam.add_argument("--cabecalho", help="arquivo JSON com nome, id, exame, data, serie, idade, sexo e aquisicao")
    exam.add_argument("--nucleos", type=int, help="núcleos do processador a usar (padrão: até 8)")
    exam.add_argument("--progresso", help="arquivo onde gravar o andamento (fração e mensagem)")
    exam.add_argument("--historico", help="pasta do histórico deste Mac (o das lesões fica na subpasta lesoes)")
    for option in ("idade", "sexo", "nome", "id", "data", "serie"):
        exam.add_argument(f"--{option}", type=float if option == "idade" else str)
    exam.set_defaults(run=run_exam_command)
    check = commands.add_parser("verificar", help="diz se a rede das lesões está instalada")
    check.set_defaults(run=run_check_command)
    args = parser.parse_args(argv)
    signal.signal(signal.SIGTERM, _stop)
    try:
        return args.run(args)
    except (ValueError, OSError, RuntimeError) as error:
        from neurolaudo.volumetry.pipeline import error_text

        print(f"Erro: {error_text(error)}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
