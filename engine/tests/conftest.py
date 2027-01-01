import os
import sys

ENGINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ENGINE)
sys.path.insert(0, os.path.join(ENGINE, "scripts"))

# As páginas desenhadas com o ajuste de fábrica, o do Mac do usuário: um ajuste próprio desta máquina escondeu um nome que saía da margem.
import matplotlib  # noqa: E402

os.environ["MATPLOTLIBRC"] = os.path.join(matplotlib.get_data_path(), "matplotlibrc")
matplotlib.rcdefaults()
