export APP RATO RAIZ BANCO RUNNER_TEMP; export SAIDA="$PWD"
cat > "$RAIZ/mac/teste/p2.sh" <<'FIMDOIS'
#!/bin/bash
# Dois monitores, com imagens nos dois: uma etapa de isix.yml. Os servidores do GitHub só têm uma tela; a segunda é virtual (tela.m).
# Precisa de APP, RATO e RUNNER_TEMP, e dos exames sintéticos rm-encefalo e rm-encefalo-anterior em $RUNNER_TEMP/monitores e
# rm-lombar-curva em $RUNNER_TEMP/retina.
aqui="$(cd "$(dirname "$0")" && pwd)"
RAIZ="${RAIZ:-$(cd "$aqui/../.." && pwd)}"
BANCO="${BANCO:-$RUNNER_TEMP/banco}"
source "$aqui/ui.sh"
source "$aqui/passos.sh"
CO="control down, option down"

BORDA=$(rato telas | sed -n 's/^tela .*: 0,0 \([0-9]*\)x.*principal.*/\1/p' | head -1); echo "primeira tela: $BORDA"
ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/Info.plist")"
# Das janelas de `lugares`, só as da segunda tela.
na_segunda() { awk -F ' [|] ' -v borda="$BORDA" '{ split($3, p, ","); if (p[1] + 0 >= borda) print }'; }
iguais() { local agora; agora="$(lugares)"; echo "$agora"; [ "$agora" = "$1" ]; }
# Há janelas nas duas telas, e nenhuma cobre outra? repartidas QUANTAS
repartidas() {
  local l n na2 c; l="$(lugares)"; echo "$l"; n=$(grep -c . <<< "$l"); na2=$(na_segunda <<< "$l" | grep -c .); c=$(cobertas <<< "$l")
  echo "$n janelas: $((n - na2)) na primeira tela, $na2 na segunda; $c cobertas"
  [ "$n" = "$1" ] && [ "$na2" -gt 0 ] && [ "$n" -gt "$na2" ] && [ "$c" = 0 ]
}
# O par está lado a lado na primeira tela, do mesmo tamanho, e as janelas da segunda não saíram do lugar?
par_ao_lado() {
  local a b; a="$(janela t2_tirm)"; b="$(janela "Ax T2 FLAIR")"; echo "atual: $a; anterior: $b"
  [ "$(lugares | na_segunda)" = "$(na_segunda <<< "$1")" ] || return 1
  awk -v borda="$BORDA" '{ d = $5 - $1 - $3; exit !(NF == 8 && $5 < borda && d * d < 100 && $2 == $6 && $4 == $8 && ($3 - $7) ^ 2 < 100) }' <<< "$a $b"
}
# A série está ativa no IsiX? Com outro programa na frente nenhuma está: vale a primeira da ordem.
esta_ativa() {
  local nome; nome="$(/usr/bin/osascript -e 'tell application "System Events" to tell process "IsiX DICOM Viewer" to get name of (value of attribute "AXFocusedWindow")' 2>&1)"
  echo "ativa: $nome"; [[ "$nome" == "$1"* ]]
}
primeira() { local nome; nome="$(rato janelas | grep "| camada 0 |" | grep -v "^ |" | head -1)"; echo "na frente: $nome"; [[ "$nome" == "$1"* ]]; }
# O laudo (um texto do TextEdit) na frente, e a página do PACS, se houver, também à vista.
laudo() {
  osascript -e 'tell application "System Events" to tell process "TextEdit"' -e 'set frontmost to true' \
    -e 'if exists window "pacs.txt" then perform action "AXRaise" of window "pacs.txt"' \
    -e 'perform action "AXRaise" of window "laudo.txt"' -e 'end tell' >/dev/null
  sleep 1.5
}
# Põe um texto neste lugar: texto JANELA X Y LARGURA ALTURA.
texto() {
  osascript -e 'tell application "System Events" to tell process "TextEdit"' -e "set position of window \"$1\" to {$2, $3}" \
    -e "set size of window \"$1\" to {$4, $5}" -e 'end tell' >/dev/null
}
laudo_a_vista() { local a; a="$(rato avista TextEdit laudo)"; echo "laudo: $a"; [[ "$a" == "100 %"* ]]; }
laudo_coberto() { ! laudo_a_vista; }
# Espera a janela de uma série aparecer, e as outras pararem.
espera() { local i; for i in $(seq 1 30); do [ -n "$(janela "$1")" ] && break; sleep 0.5; done; sleep 4; }


na_segunda_todas() { lugares | na_segunda; }
laudo_cheio() {
  osascript -e 'tell application "TextEdit" to activate' >/dev/null; sleep 1
  osascript -e 'tell application "System Events" to tell process "TextEdit" to set value of attribute "AXFullScreen" of window "laudo.txt" to true' >/dev/null; sleep 4
  echo "tela cheia: $(osascript -e 'tell application "System Events" to tell process "TextEdit" to get value of attribute "AXFullScreen" of window 1' 2>&1)"
}
# quanto do laudo está à vista a cada meio segundo, e quem está na frente
segue() { local i; for i in $(seq 1 ${1:-8}); do printf '%s ' "$(rato avista TextEdit laudo | cut -d';' -f1)"; sleep 0.4; done; echo "| na frente: $(foco)"; }
ligar() { osascript -e 'tell application "TextEdit" to activate' >/dev/null; sleep 2; }
N="$(basename "$BANCO")"; B="00003456-0000-1234-0000-000100000000"
lista() { echo "$(rato avista "IsiX DICOM Viewer" "$N" | cut -d';' -f1); $(rato janelas | grep "$N" | head -1)"; }
tudo() { echo "  laudo: $(rato avista TextEdit laudo | cut -d';' -f1); imagens: $(imagens), na segunda tela: $(lugares | na_segunda | grep -c .); na frente: $(foco)"; }
chaves() { for k in "$@"; do echo "  $k: $(defaults read "$ID" $k 2>/dev/null | tr -d '\n ')"; done; }

ativa() { /usr/bin/osascript -e 'tell application "System Events" to tell process "IsiX DICOM Viewer" to get name of (value of attribute "AXFocusedWindow")' 2>&1; }
clica_todas() {
  local s p
  lugares | cut -d'|' -f1 | sed 's/ *$//' | while read -r s; do
    p="$(na_imagem "$s" 64 64)"; rato clique "$p" >/dev/null; sleep 0.9; echo "  clique em $s $p: ativa $(ativa)"; sleep 1.4; echo "     depois: $(ativa)"
  done
}

reg() { log show --start "$1" --style compact --predicate 'subsystem == "app.neurolaudo.isixplugin"' 2>/dev/null | grep -v "^Timestamp" | sed 's/^[0-9-]* \([0-9:.]*\).*isixplugin[^ ]* */\1  /' | cut -c1-220 | tail -${2:-30}; }
ordem() { rato janelas | grep "camada 0" | grep -v "^ |" | head -${1:-14} | cut -c1-90; }
fotos() { screencapture -x "$SAIDA/$1-1.jpg" "$SAIDA/$1-2.jpg" 2>/dev/null || true; for q in "$SAIDA/$1-1.jpg" "$SAIDA/$1-2.jpg"; do [ -f "$q" ] && sips -s format jpeg -Z 1280 "$q" --out "$q" >/dev/null 2>&1; done; }

por() { osascript -e "tell application \"System Events\" to tell process \"IsiX DICOM Viewer\"" -e "set w to first window whose name starts with \"$1\"" -e "set position of w to {$2, $3}" -e "set size of w to {$4, $5}" -e "set position of w to {$2, $3}" -e "end tell" 2>&1 | cut -c1-120; }
mprs() { rato janelas | grep "camada 0" | grep "^MPR" | cut -c1-110; }
agora() { date '+%Y-%m-%d %H:%M:%S'; }
segundos() { local i; for i in $(seq 1 $1); do echo "$(date +%T) $(mprs | tr '\n' ';')"; sleep 1; done; }
pkill -x TextEdit; fechar_isix; segunda_tela 2560 1440 >/dev/null
for k in NonViewerScreenIdentities NonViewerScreens ReserveScreenForDB DatabaseScreen DatabaseScreenPlace DBWindowFrame; do defaults delete "$ID" $k 2>/dev/null; done
defaults write "$ID" NeuroLaudoTeclasNoLaudo -bool YES; abrir_isix; sleep 2; frente
echo "Laudo de teste" > "$RUNNER_TEMP/laudo.txt"; open -F -a TextEdit "$RUNNER_TEMP/laudo.txt"; sleep 4; texto laudo.txt 0 31 1900 950; ligar
cat > "$RUNNER_TEMP/mw.py" <<'EOFMW'
"""Gera um dia de trabalho de mentira: vários exames sintéticos, com nomes de série no estilo dos fabricantes.

Uso: python engine/scripts/make_worklist.py pasta_saida [exame ...]
Cada exame sai em uma pasta com o nome da chave em EXAMES. São fantomas: nenhum dado de paciente. Servem para
testar protocolos de exibição, técnica do laudo e medidas; o contraste imita o de cada sequência, sem rigor.
Os de GRANDES têm o tamanho de um exame de verdade (512 x 512, séries de centenas de cortes) e só saem se pedidos pelo nome.
"""
from __future__ import annotations

import os
import sys

import numpy as np
from pydicom.dataset import Dataset, FileMetaDataset
from pydicom.uid import CTImageStorage, ExplicitVRLittleEndian, MRImageStorage, SecondaryCaptureImageStorage, generate_uid

AR, OSSO, BRANCA, CINZENTA, LIQUOR, LESAO, VASO, GORDURA = range(8)
SP = 1.6                                                 # mm por voxel do volume de rótulos
N = 128


def _grade():
    c = (np.arange(N) - (N - 1) / 2) * SP
    return np.meshgrid(c, c, c, indexing="ij")           # Z, Y, X em mm (LPS: +x esquerda, +y posterior, +z cranial)


def cranio(lesao: float = 1.0) -> np.ndarray:
    Z, Y, X = _grade()
    v = np.full(Z.shape, AR, np.uint8)
    v[(X / 78) ** 2 + (Y / 95) ** 2 + (Z / 80) ** 2 <= 1] = GORDURA
    v[(X / 74) ** 2 + (Y / 91) ** 2 + (Z / 76) ** 2 <= 1] = OSSO
    dentro = (X / 69) ** 2 + (Y / 86) ** 2 + (Z / 71) ** 2
    v[dentro <= 1] = LIQUOR
    v[dentro <= 0.92] = CINZENTA
    v[dentro <= 0.74] = BRANCA
    for lado in (-1, 1):
        v[((X - lado * 9) / 6) ** 2 + ((Y + 5) / 30) ** 2 + ((Z - 10) / 14) ** 2 <= 1] = LIQUOR
    if lesao > 0:
        v[((X + 38) / (14 * lesao)) ** 2 + ((Y - 10) / (10 * lesao)) ** 2 + ((Z - 8) / (12 * lesao)) ** 2 <= 1] = LESAO
    return v


def cabeca(lesao: float = 0, flexao: float = 0) -> np.ndarray:
    """Um crânio com frente e trás diferentes, como o de verdade: testa alta, occipital baixo, seios, órbitas, cerebelo e ventrículos.
    `lesao`: tamanho de uma lesão à direita; `flexao`: quantos graus o queixo está mais perto do peito."""
    Z, Y, X = _grade()
    a = np.radians(flexao)
    Y, Z = Y * np.cos(a) - Z * np.sin(a), Y * np.sin(a) + Z * np.cos(a)
    v = np.full(Z.shape, AR, np.uint8)
    frente = (X / 70) ** 2 + ((Y + 25) / 62) ** 2 + ((Z - 16) / 70) ** 2
    tras = (X / 70) ** 2 + ((Y - 30) / 60) ** 2 + ((Z + 20) / 58) ** 2
    dentro, lado = np.minimum(frente, tras), np.abs(X)
    v[dentro <= 1.08] = GORDURA
    v[dentro <= 1] = OSSO
    miolo = dentro <= 0.86
    v[miolo] = BRANCA
    v[miolo & (dentro > 0.7)] = CINZENTA
    v[miolo & (lado < 45) & (Y > 25) & (Z > -60) & (Z < -15)] = CINZENTA         # cerebelo
    v[miolo & (np.abs(lado - 12) < 6) & (np.abs(Y) < 30) & (Z > 0) & (Z < 30)] = LIQUOR
    v[(dentro <= 0.97) & (np.abs(lado - 30) < 16) & (Y < -45) & (Z > -45) & (Z < -18)] = GORDURA                # órbitas
    v[(dentro <= 0.97) & (lado < 12) & (Y < -50) & (Z > -60) & (Z < 5)] = AR
    if lesao > 0:
        v[((X + 36) / (14 * lesao)) ** 2 + ((Y - 8) / (10 * lesao)) ** 2 + ((Z - 14) / (12 * lesao)) ** 2 <= 1] = LESAO
    return v


def coluna(curva=None) -> np.ndarray:
    Z, Y, X = _grade()
    v = np.full(Z.shape, AR, np.uint8)
    v[(np.abs(X) <= 80) & (np.abs(Y) <= 90)] = GORDURA
    if curva is not None:                                # em volta da coluna, o que distingue um nível do outro
        lado = np.abs(X)
        v[(lado > 55) & (lado < 66) & (np.abs(Y) < 45) & (Z < -45)] = OSSO                                      # ilíacos
        v[((lado - 52) / 18) ** 2 + ((Y - 5) / 20) ** 2 + ((Z - 62) / 42) ** 2 <= 1] = LESAO                    # rins
        Z, Y = curva(Z, Y)                               # daqui em diante, ao longo da coluna e através dela
        v[(lado - 34) ** 2 + (Y + 12) ** 2 <= (13 - Z / 12) ** 2] = CINZENTA                                    # psoas
    corpo = (np.abs(X) <= 20) & (Y >= -30) & (Y <= 2)
    fase = np.mod(Z, 36)
    v[corpo & (fase < 27)] = BRANCA
    v[corpo & (fase >= 27)] = CINZENTA
    v[corpo & (fase >= 27) & (np.abs(Z - 32) < 8)] = LESAO                       # um disco diferente dos outros
    v[(np.abs(X) <= 9) & (Y > 2) & (Y <= 18)] = LIQUOR
    v[(X ** 2 + (Y - 10) ** 2) <= 4.5 ** 2] = CINZENTA
    v[(np.abs(X) <= 22) & (Y > 18) & (Y <= 24)] = OSSO
    return v


class Lordose:
    """A linha da parede posterior de uma coluna lombar: no sacro ela sobe para a frente (35 graus) e em T12, para trás."""
    s = np.arange(-130, 130, 0.5)                        # mm ao longo da coluna; os discos ficam em -76,5, -40,5, -4,5, 31,5 e 67,5
    angulo = np.radians(np.interp(s, [-90, 100], [35, -12]))
    y = -np.cumsum(np.sin(angulo)) * 0.5
    z = np.cumsum(np.cos(angulo)) * 0.5
    y, z = y - np.interp(0, s, y) + 10, z - np.interp(0, s, z)

    def __call__(self, Z, Y):
        """Para cada ponto, o lugar ao longo da coluna e a distância atrás da parede posterior."""
        z, y = Z[:, :, 0].ravel(), Y[:, :, 0].ravel()
        perto = ((z[:, None] - self.z) ** 2 + (y[:, None] - self.y) ** 2).argmin(1)
        a = self.angulo[perto]
        atras = (y - self.y[perto]) * np.cos(a) + (z - self.z[perto]) * np.sin(a)
        return tuple(np.broadcast_to(m.reshape(Z.shape[:2])[:, :, None], Z.shape) for m in (self.s[perto], atras))

    def blocos(self, vol, desvios=(0, 0, 0, 0, 0), adiante=0):
        """O axial de uma lombar de verdade: quatro cortes a cada 5 mm em cada disco, no plano dele. De baixo para cima.
        `desvios`: quantos graus cada bloco saiu do plano do disco; `adiante`: quanto o meio da imagem está à frente do meio do disco."""
        for disco, desvio in zip((-76.5, -40.5, -4.5, 31.5, 67.5), desvios):
            a, y, z = (float(np.interp(disco, self.s, m)) for m in (self.angulo, self.y, self.z))
            centro = np.array([0, y, z]) - 14 * np.array([0, np.cos(a), np.sin(a)])
            a += np.radians(desvio)
            atras, acima = np.array([0, np.cos(a), np.sin(a)]), np.array([0, -np.sin(a), np.cos(a)])
            for passo in (-7.5, -2.5, 2.5, 7.5):
                yield _inclinado(vol, centro + passo * acima - adiante * atras, a)


def pescoco() -> np.ndarray:
    """Dois tubos fazem de carótidas: calibre de 6 mm, com um trecho de 2,4 mm à direita (60 % pelo NASCET)."""
    Z, Y, X = _grade()
    v = np.full(Z.shape, AR, np.uint8)
    v[(X / 70) ** 2 + (Y / 70) ** 2 <= 1] = GORDURA
    v[(np.abs(X) <= 14) & (np.abs(Y - 20) <= 14)] = OSSO
    for lado in (-1, 1):
        raio = np.full(Z.shape, 3.0)
        if lado == -1:
            raio[np.abs(Z) <= 8] = 1.6
        v[(X - lado * 30) ** 2 + (Y + 5) ** 2 <= raio ** 2] = VASO
    return v


# Valor de cada tecido em cada tipo de imagem, na ordem AR, OSSO, BRANCA, CINZENTA, LIQUOR, LESAO, VASO, GORDURA.
CONTRASTES = {
    "tc": [-1000, 1000, 32, 40, 6, 65, 45, -90], "tc+": [-1000, 1000, 36, 46, 6, 80, 320, -90],
    "t1": [5, 30, 700, 520, 150, 380, 200, 900], "t1+": [5, 30, 720, 560, 150, 1000, 1000, 900],
    "t2": [5, 30, 380, 520, 1000, 850, 100, 700], "flair": [5, 30, 430, 560, 80, 950, 200, 500],
    "stir": [5, 60, 300, 380, 950, 900, 200, 60], "dwi": [5, 20, 330, 400, 120, 1000, 100, 60],
    "adc": [0, 0, 780, 850, 2900, 420, 300, 200], "swi": [5, 20, 600, 640, 700, 150, 120, 500],
    "tof": [5, 60, 200, 180, 40, 260, 1000, 260],
    "dp": [5, 30, 620, 780, 700, 850, 250, 800],
}
PLANOS = {"ax": [1, 0, 0, 0, 1, 0], "cor": [1, 0, 0, 0, 0, -1], "sag": [0, 1, 0, 0, 0, -1]}
# O axial em blocos: em outro exame, o técnico inclina e centra cada um de um jeito um pouco diferente.
BLOCOS = {"discos": {}, "discos-antes": dict(desvios=(-6, -4, 0, 3, 5), adiante=8)}


GANTRY = 20                                              # graus: os cortes do plano "gantry" são inclinados e seguem a mesa


def _inclinado(vol, centro, a):
    """Um corte axial inclinado `a` radianos, com o meio da imagem em `centro`; a posição do primeiro pixel e a orientação."""
    meio, atras = (N - 1) / 2, np.array([0, np.cos(a), np.sin(a)])
    canto = centro - meio * SP * (atras + np.array([1, 0, 0]))
    linha, coluna_ = np.meshgrid(np.arange(N), np.arange(N), indexing="ij")
    pontos = canto + SP * (linha[..., None] * atras + coluna_[..., None] * np.array([1, 0, 0]))
    x, yy, zz = (np.rint(pontos[..., k] / SP + meio).astype(int) for k in range(3))
    fora = (np.minimum(yy, zz) < 0) | (np.maximum(yy, zz) >= N)
    corte = vol[zz.clip(0, N - 1), yy.clip(0, N - 1), x.clip(0, N - 1)]
    return np.where(fora, AR, corte).astype(np.uint8), canto, [1, 0, 0, 0, float(np.cos(a)), float(np.sin(a))]


def _cortes(vol, plano, passo):
    """Os cortes do volume no plano pedido, com a posição do primeiro pixel e a orientação de cada um."""
    if plano in BLOCOS:
        yield from Lordose().blocos(vol, **BLOCOS[plano])
        return
    if plano == "gantry":
        for z in np.arange(-60, 80, passo):
            yield _inclinado(vol, np.array([0, 0, z]), np.radians(GANTRY))
        return
    o = -(N - 1) / 2 * SP
    topo = (N - 1) / 2 * SP
    salto = max(1, round(passo / SP))
    # Um passo menor que o voxel repete o mesmo corte do volume em posições seguidas.
    lugares = [(i, i * SP) for i in range(8, N - 8, salto)] if passo >= SP else \
        [(int(d / SP + 1e-6), d) for d in np.arange(8 * SP, (N - 8) * SP, passo)]
    for i, d in lugares:
        c = o + d
        if plano == "ax":
            yield vol[i], [o, o, c], PLANOS[plano]
        elif plano == "cor":
            yield vol[::-1, i], [o, c, topo], PLANOS[plano]
        else:
            yield vol[::-1, :, i], [c, o, topo], PLANOS[plano]


def grava(out, vol, series, *, modalidade, nome, ident, exame, data, sexo="F", nascimento="19580301", fabricante="SIEMENS",
          campo=None, instituicao="CLINICA FANTOMA", hora="080000", sufixo="", escala=1, mesa=(0, 0, 0), protocolo=None):
    """Grava um exame. Cada série: (descrição, contraste, plano, passo em mm, extras do cabeçalho). `escala` multiplica a matriz;
    `mesa`: quanto a mesa deslocou o paciente, em mm. `_faixa` nos extras: as alturas, em mm, entre as quais ficam os cortes axiais; `_lado`: o mesmo nos sagitais, de um lado ao outro; `_ecos`:
    (contraste, TE) de cada eco, todos na mesma série; `_margem`: quantos pixels de ar a mais em volta, como em um campo de visão maior; `_referencia`: antes dos cortes, um sagital do meio, como nas reformatações da GE.
    `protocolo`: o nome do protocolo do aparelho, um só para o exame inteiro."""
    estudo, quadro = generate_uid(), generate_uid()
    rng = np.random.default_rng(3)
    for numero, (descricao, contraste, plano, passo, extras) in enumerate(series, start=1):
        uid = generate_uid()
        pasta = os.path.join(out, f"{numero:02d}")
        os.makedirs(pasta, exist_ok=True)
        tc = contraste.startswith("tc")
        cortes = list(_cortes(vol, plano, passo))
        if extras.get("_um"):
            cortes = cortes[len(cortes) // 2:][:1]
        if "_faixa" in extras:
            cortes = [c for c in cortes if extras["_faixa"][0] <= c[1][2] <= extras["_faixa"][1]]
        if "_lado" in extras:
            cortes = [c for c in cortes if extras["_lado"][0] <= c[1][0] <= extras["_lado"][1]]
        if extras.get("_referencia"):
            lado = list(_cortes(vol, "sag", 5))
            cortes.insert(0, lado[len(lado) // 2])
        ecos = extras.get("_ecos", [(contraste, None)])
        imagens = [(c, te, eco, corte) for eco, (c, te) in enumerate(ecos, start=1) for corte in cortes]
        for k, (nome_contraste, te, eco, (rotulos, posicao, orientacao)) in enumerate(imagens, start=1):
            tabela = np.array(CONTRASTES[nome_contraste], np.float32)
            if extras.get("_margem"):
                margem = extras["_margem"]
                rotulos = np.pad(rotulos, margem, constant_values=AR)
                posicao = [p - margem * SP * (l + c) for p, l, c in zip(posicao, orientacao[:3], orientacao[3:])]
            rotulos = rotulos.repeat(escala, 0).repeat(escala, 1)
            classe = CTImageStorage if tc else MRImageStorage
            if extras.get("_captura"):
                classe = SecondaryCaptureImageStorage
            meta = FileMetaDataset()
            meta.MediaStorageSOPClassUID = classe
            meta.MediaStorageSOPInstanceUID = generate_uid()
            meta.TransferSyntaxUID = ExplicitVRLittleEndian
            ds = Dataset()
            ds.file_meta = meta
            ds.SOPClassUID, ds.SOPInstanceUID = classe, meta.MediaStorageSOPInstanceUID
            ds.StudyInstanceUID, ds.SeriesInstanceUID, ds.FrameOfReferenceUID = estudo, uid, quadro
            ds.PatientName, ds.PatientID, ds.PatientBirthDate, ds.PatientSex = f"FANTOMA^{nome}", ident, nascimento, sexo
            ds.StudyDate, ds.StudyTime, ds.StudyDescription = data, hora, exame
            ds.AccessionNumber, ds.InstitutionName, ds.Manufacturer = ident + data[2:] + sufixo, instituicao, fabricante
            ds.Modality, ds.SeriesDescription, ds.SeriesNumber, ds.InstanceNumber = modalidade, descricao, numero, k
            ds.ImageType = ["ORIGINAL", "PRIMARY", "AXIAL" if plano in ("ax", "gantry") or plano in BLOCOS else "MPR"]
            ds.ImagePositionPatient, ds.ImageOrientationPatient = [round(float(p + m), 3) for p, m in zip(posicao, mesa)], [round(float(p), 6) for p in orientacao]
            ds.PixelSpacing, ds.SliceThickness = [SP / escala, SP / escala], passo
            if campo:
                ds.MagneticFieldStrength = campo
            if protocolo:
                ds.ProtocolName = protocolo
            if te:
                ds.EchoTime, ds.EchoNumbers = te, eco
            for chave, valor in extras.items():
                if not chave.startswith("_"):
                    setattr(ds, chave, valor)
            ds.Rows, ds.Columns = rotulos.shape
            ds.SamplesPerPixel, ds.PhotometricInterpretation = 1, "MONOCHROME2"
            ds.BitsAllocated, ds.BitsStored, ds.HighBit = 16, 16 if tc else 12, 15 if tc else 11
            ds.PixelRepresentation = 1 if tc else 0
            valores = tabela[rotulos] + rng.normal(0, 3 if tc else 14, rotulos.shape) * (rotulos != AR)
            if tc:
                ds.RescaleIntercept, ds.RescaleSlope, ds.WindowCenter, ds.WindowWidth = -1024, 1, 40, 80
                ds.PixelData = (valores + 1024).astype(np.int16).tobytes()
            else:
                # Os aparelhos gravam a janela de cada série; sem ela, o visualizador a calcula do primeiro corte.
                claro = max(v for v, tecido in zip(tabela, range(8)) if tecido != LESAO)
                ds.WindowCenter, ds.WindowWidth = round(float(claro) / 2), round(float(claro))
                ds.PixelData = np.clip(valores, 0, 4095).astype(np.uint16).tobytes()
            ds.save_as(os.path.join(pasta, f"IM{k:04d}.dcm"), enforce_file_format=True)


GD = {"ContrastBolusAgent": "GADOLINIO"}
IODO = {"ContrastBolusAgent": "IODO"}
RM_SIEMENS = [
    ("localizer", "t1", "sag", 30, {}), ("ep2d_diff_3scan_trace_p2_TRACEW", "dwi", "ax", 5, {}),
    ("ep2d_diff_3scan_trace_p2_ADC", "adc", "ax", 5, {}), ("t2_tirm_tra_dark-fluid", "flair", "ax", 5, {}),
    ("t2_tse_tra_512", "t2", "ax", 5, {}), ("SWI_Images", "swi", "ax", 5, {}), ("t1_mprage_sag_p2_iso", "t1", "sag", 1.6, {}),
    ("t1_mprage_sag_p2_iso_GD", "t1+", "sag", 1.6, GD),
]
RM_GE = [
    ("3-pl Loc", "t1", "sag", 30, {}), ("Ax DWI b1000", "dwi", "ax", 5, {}), ("ADC (10^-6 mm2/s)", "adc", "ax", 5, {}),
    ("Ax T2 FLAIR FS", "flair", "ax", 5, {}), ("Ax T2 PROPELLER", "t2", "ax", 5, {}), ("Ax SWAN", "swi", "ax", 5, {}),
    ("Sag T1 FLAIR", "t1", "sag", 5, {}),
]
COLUNA_SIEMENS = [
    ("localizer", "t1", "sag", 30, {}), ("t2_tse_sag", "t2", "sag", 5, {}), ("t1_tse_sag", "t1", "sag", 5, {}),
    ("t2_tirm_sag", "stir", "sag", 5, {}), ("t2_tse_tra", "t2", "ax", 5, {}), ("t1_tse_tra", "t1", "ax", 5, {}),
]
EXAMES = {
    "tc-cranio": dict(vol=cranio, modalidade="CT", nome="TC CRANIO", ident="PL01", exame="TC - Cranio ou sela turcica ou orbitas", data="20261229", series=[
        ("Topograma 0.6 T20s", "tc", "cor", 5, {"_um": True}), ("Cranio 5.0 H31s", "tc", "ax", 5, {"ConvolutionKernel": "H31s"}),
        ("Cranio 1.0 H31s", "tc", "ax", 1.6, {"ConvolutionKernel": "H31s"}), ("Cranio 1.0 H60s", "tc", "ax", 1.6, {"ConvolutionKernel": "H60s"}),
        ("Cor 3.0", "tc", "cor", 3.2, {}), ("Sag 3.0", "tc", "sag", 3.2, {}), ("Patient Protocol", "tc", "ax", 5, {"_um": True, "_captura": True})]),
    "tc-cranio-anterior": dict(vol=lambda: cranio(0.7), modalidade="CT", nome="TC CRANIO", ident="PL01", exame="TC CRANIO", data="20261110", series=[
        ("Cranio 5.0 H31s", "tc", "ax", 5, {}), ("Osso 1.0 H60s", "tc", "ax", 1.6, {})]),
    # O mesmo paciente com o gantry inclinado hoje e reto antes, com a mesa 45 mm mais baixa.
    "tc-gantry": dict(vol=cabeca, modalidade="CT", nome="TC GANTRY", ident="PL15", exame="TC CRANIO", data="20261229", series=[
        ("Cranio 5.0 inclinado", "tc", "gantry", 5, {"GantryDetectorTilt": GANTRY})]),
    "tc-gantry-anterior": dict(vol=cabeca, modalidade="CT", nome="TC GANTRY", ident="PL15", exame="TC CRANIO", data="20261110", mesa=(0, 0, -45), series=[
        ("Cranio 5.0 reto", "tc", "ax", 5, {})]),
    "tc-avc": dict(vol=pescoco, modalidade="CT", nome="AVC", ident="PL02", exame="ANGIO TC ARTERIAL CERVICAL E INTRACRANIANA", data="20261229",
                   fabricante="GE MEDICAL SYSTEMS", series=[
        ("SCOUT", "tc", "cor", 5, {"_um": True}), ("AX CRANIO SEM CONTRASTE", "tc", "ax", 5, {}), ("ANGIO 0.6", "tc+", "ax", 1.6, IODO),
        ("MIP AX 10mm", "tc+", "ax", 10, IODO), ("MIP COR", "tc+", "cor", 10, IODO), ("MIP SAG", "tc+", "sag", 10, IODO), ("Dose Report", "tc", "ax", 5, {"_um": True, "_captura": True})]),
    "rm-encefalo": dict(vol=cranio, modalidade="MR", nome="RM ENCEFALO", ident="PL03", exame="RM ENCEFALO", data="20261229", campo=3, series=RM_SIEMENS),
    "rm-encefalo-anterior": dict(vol=lambda: cranio(0.6), modalidade="MR", nome="RM ENCEFALO", ident="PL03", exame="RM ENCEFALO", data="20260110",
                                 campo=1.5, fabricante="GE MEDICAL SYSTEMS", series=RM_GE),
    # Um T1 3D hoje (sagital) e outro meses antes (axial), com a cabeça mais fletida e a mesa em outro lugar: U com o MPR na frente põe os
    # dois no mesmo ponto, na mesma inclinação e do mesmo tamanho. O campo de visão do anterior é maior.
    "rm-3d": dict(vol=lambda: cabeca(1), modalidade="MR", nome="RM 3D", ident="PL17", exame="RM ENCEFALO", data="20261229", campo=3, series=[
        RM_SIEMENS[0], RM_SIEMENS[3], RM_SIEMENS[6]]),
    "rm-3d-anterior": dict(vol=lambda: cabeca(0.6, flexao=14), modalidade="MR", nome="RM 3D", ident="PL17", exame="RM ENCEFALO", data="20260210", campo=1.5,
                           fabricante="GE MEDICAL SYSTEMS", mesa=(5, -8, -32), series=[RM_GE[0], RM_GE[3], ("Ax T1 BRAVO", "t1", "ax", 1.6, {"_margem": 30})]),
    # O T1 3D de hoje tem contraste; o anterior só o fez com contraste em 5 mm, e o 3D dele é sem contraste e de outro plano.
    "rm-3d-gd": dict(vol=lambda: cabeca(1), modalidade="MR", nome="RM 3D GD", ident="PL20", exame="RM ENCEFALO", data="20261229", campo=3, series=[
        RM_SIEMENS[0], RM_SIEMENS[3], RM_SIEMENS[7]]),
    "rm-3d-gd-anterior": dict(vol=lambda: cabeca(0.6, flexao=14), modalidade="MR", nome="RM 3D GD", ident="PL20", exame="RM ENCEFALO", data="20260210",
                              campo=1.5, fabricante="GE MEDICAL SYSTEMS", mesa=(5, -8, -32), series=[
        RM_GE[0], RM_GE[3], ("Ax T1 +C", "t1+", "ax", 5, GD), ("Ax T1 BRAVO", "t1", "ax", 1.6, {"_margem": 30})]),
    # O anterior só tem cortes de 5 mm: no lugar do MPR dele, a série, que pode ser a de contraste no axial ou no coronal.
    "rm-3d-5mm": dict(vol=lambda: cabeca(1), modalidade="MR", nome="RM 3D 5MM", ident="PL22", exame="RM ENCEFALO", data="20261229", campo=3, series=[
        RM_SIEMENS[0], RM_SIEMENS[3], RM_SIEMENS[7]]),
    "rm-3d-5mm-anterior": dict(vol=lambda: cabeca(0.6, flexao=14), modalidade="MR", nome="RM 3D 5MM", ident="PL22", exame="RM ENCEFALO", data="20260210",
                               campo=1.5, fabricante="GE MEDICAL SYSTEMS", mesa=(5, -8, -32), series=[
        RM_GE[0], RM_GE[3], ("Ax T1 +C", "t1+", "ax", 5, GD), ("Cor T1 +C", "t1+", "cor", 5, GD)]),
    # A TC de crânio do plantão: 5 mm para ler, 1 mm em partes moles e em osso; no controle, a cabeça mais fletida e a mesa em outro lugar.
    "tc-3d": dict(vol=lambda: cabeca(1), modalidade="CT", nome="TC 3D", ident="PL18", exame="TC CRANIO", data="20261229", series=[
        ("Topograma 0.6 T20s", "tc", "cor", 5, {"_um": True}), ("Cranio 5.0 H31s", "tc", "ax", 5, {"ConvolutionKernel": "H31s"}),
        ("Cranio 1.0 H60s", "tc", "ax", 1.6, {"ConvolutionKernel": "H60s"}), ("Cranio 1.0 H31s", "tc", "ax", 1.6, {"ConvolutionKernel": "H31s"})]),
    "tc-3d-anterior": dict(vol=lambda: cabeca(0.6, flexao=14), modalidade="CT", nome="TC 3D", ident="PL18", exame="TC CRANIO", data="20261228",
                           mesa=(5, -8, -32), series=[
        ("Cranio 5.0 H31s", "tc", "ax", 5, {"ConvolutionKernel": "H31s"}), ("Cranio 1.0 H60s", "tc", "ax", 1.6, {"ConvolutionKernel": "H60s"}),
        ("Cranio 1.0 H31s", "tc", "ax", 1.6, {"ConvolutionKernel": "H31s"})]),
    # Um volume fino feito com o gantry inclinado: o IsiX só faz o MPR depois de corrigir a inclinação.
    "tc-gantry-fina": dict(vol=lambda: cabeca(1), modalidade="CT", nome="TC GANTRY FINA", ident="PL19", exame="TC CRANIO", data="20261229", series=[
        ("Cranio 5.0 inclinado", "tc", "gantry", 5, {"GantryDetectorTilt": GANTRY}), ("Cranio 1.0 inclinado", "tc", "gantry", 1.6, {"GantryDetectorTilt": GANTRY})]),
    "tc-gantry-fina-anterior": dict(vol=lambda: cabeca(0.6, flexao=14), modalidade="CT", nome="TC GANTRY FINA", ident="PL19", exame="TC CRANIO", data="20261110",
                                    mesa=(5, -8, -32), series=[
        ("Cranio 5.0 inclinado", "tc", "gantry", 5, {"GantryDetectorTilt": GANTRY}), ("Cranio 1.0 inclinado", "tc", "gantry", 1.6, {"GantryDetectorTilt": GANTRY})]),
    "rm-lombar": dict(vol=coluna, modalidade="MR", nome="RM LOMBAR", ident="PL04", exame="RM COLUNA LOMBAR", data="20261229", campo=1.5,
                      series=COLUNA_SIEMENS),
    # Com a curva de uma lombar de verdade e o axial em blocos, cada um no plano do disco.
    "rm-lombar-curva": dict(vol=lambda: coluna(Lordose()), modalidade="MR", nome="RM LOMBAR CURVA", ident="PL13", exame="RM COLUNA LOMBAR",
                            data="20261229", campo=1.5, series=[(n, c, "discos" if p == "ax" else p, e, x) for n, c, p, e, x in COLUNA_SIEMENS]),
    "rm-lombar-curva-anterior": dict(vol=lambda: coluna(Lordose()), modalidade="MR", nome="RM LOMBAR CURVA", ident="PL13", exame="RM COLUNA LOMBAR",
                                     data="20260310", campo=1.5, mesa=(4, 6, -30),
                                     series=[(n, c, "discos-antes" if p == "ax" else p, e, x) for n, c, p, e, x in COLUNA_SIEMENS]),
    # O axial em dois blocos, o de baixo feito primeiro, como em tantos exames de verdade: a tecla K passa de um para o outro.
    "rm-coluna-partes": dict(vol=lambda: coluna(Lordose()), modalidade="MR", nome="RM COLUNA PARTES", ident="PL14", exame="RM COLUNA LOMBAR",
                             data="20261229", campo=1.5, fabricante="GE MEDICAL SYSTEMS", series=[
        # A primeira imagem do localizador fica longe do meio, como em uma cervical real: o IsiX põe na altura dela a série que toma a janela.
        ("3-pl Loc", "t1", "sag", 30, {"_lado": (20, 95)}), ("Sag T2 FSE", "t2", "sag", 5, {}), ("Sag T1 FSE", "t1", "sag", 5, {}), ("Sag STIR", "stir", "sag", 5, {}),
        ("Ax T2 LOWER", "t2", "ax", 5, {"_faixa": (-115, 10)}), ("Ax T2 UPPER", "t2", "ax", 5, {"_faixa": (0, 115)}),
        ("Ax T1 LOWER", "t1", "ax", 5, {"_faixa": (-115, 10)}), ("Ax T1 UPPER", "t1", "ax", 5, {"_faixa": (0, 115)})]),
    # O mesmo paciente meses antes, com a mesa em outro lugar e os blocos com outros nomes e outro corte entre eles: a tecla U tem de abrir o
    # bloco que cobre o nível.
    "rm-coluna-partes-anterior": dict(vol=lambda: coluna(Lordose()), modalidade="MR", nome="RM COLUNA PARTES", ident="PL14", exame="RM COLUNA LOMBAR",
                                      data="20260310", campo=1.5, fabricante="GE MEDICAL SYSTEMS", mesa=(4, 6, -30), series=[
        ("Sag T2 FSE", "t2", "sag", 5, {}), ("Sag T1 FSE", "t1", "sag", 5, {}),
        ("Ax T2 L3-S1", "t2", "ax", 5, {"_faixa": (-115, 25)}), ("Ax T2 T12-L3", "t2", "ax", 5, {"_faixa": (15, 115)})]),
    "rm-cervical": dict(vol=coluna, modalidade="MR", nome="RM CERVICAL", ident="PL05", exame="RESSONANCIA MAGNETICA DA COLUNA CERVICAL", data="20261229",
                        campo=3, fabricante="GE MEDICAL SYSTEMS", series=[
        ("Sag T2 FSE", "t2", "sag", 5, {}), ("Sag T1 FSE", "t1", "sag", 5, {}), ("Sag STIR", "stir", "sag", 5, {}), ("Ax T2 FSE", "t2", "ax", 5, {}),
        ("Ax MERGE", "t2", "ax", 5, {}), ("Sag T1 FSE +C", "t1+", "sag", 5, GD)]),
    "rm-hipofise": dict(vol=cranio, modalidade="MR", nome="RM HIPOFISE", ident="PL06", exame="RM SELA TURCICA", data="20261229", campo=3, series=[
        ("t1_tse_sag", "t1", "sag", 3.2, {}), ("t1_tse_cor", "t1", "cor", 3.2, {}), ("t2_tse_cor", "t2", "cor", 3.2, {}),
        ("t1_tse_cor_dinamico", "t1+", "cor", 3.2, GD), ("t1_tse_cor_GD", "t1+", "cor", 3.2, GD), ("t1_tse_sag_GD", "t1+", "sag", 3.2, GD)]),
    "angio-rm": dict(vol=pescoco, modalidade="MR", nome="ANGIO RM", ident="PL07", exame="ANGIO RM ARTERIAL CEREBRAL", data="20261229", campo=3, series=[
        ("TOF_3D_multi-slab", "tof", "ax", 1.6, {}), ("TOF_3D_multi-slab_MIP_COR", "tof", "cor", 10, {}), ("TOF_3D_multi-slab_MIP_SAG", "tof", "sag", 10, {})]),
    "tc-lombar": dict(vol=coluna, modalidade="CT", nome="TC LOMBAR", ident="PL08", exame="TC COLUNA LOMBO-SACRA", data="20261229", series=[
        ("AX PARTES MOLES", "tc", "ax", 3.2, {}), ("AX OSSO", "tc", "ax", 1.6, {}), ("SAG OSSO", "tc", "sag", 3.2, {}), ("COR OSSO", "tc", "cor", 3.2, {})]),
    "tc-face": dict(vol=cranio, modalidade="CT", nome="TC FACE", ident="PL09", exame="TC SEIOS DA FACE", data="20261229", series=[
        ("AX OSSO 1.0", "tc", "ax", 1.6, {}), ("COR OSSO 1.0", "tc", "cor", 1.6, {}), ("AX PARTES MOLES 3.0", "tc", "ax", 3.2, {}), ("SAG OSSO 1.0", "tc", "sag", 1.6, {})]),
    # Como em tantos exames de verdade: o nome do protocolo é o mesmo em todas as séries (o IsiX as chama por ele), e uma série tem dois ecos
    # (o IsiX a guarda partida em duas, com o mesmo identificador). Sem agente no cabeçalho, só os nomes dizem que houve contraste. No
    # anterior, os axiais começam por uma imagem em outro plano.
    "rm-nomes": dict(vol=cranio, modalidade="MR", nome="RM NOMES", ident="PL16", exame="RM ENCEFALO", data="20261229", campo=3,
                     fabricante="GE MEDICAL SYSTEMS", protocolo="BRAIN W/O & W", series=[
        ("3-pl Loc", "t1", "sag", 30, {}), ("Ax DWI b1000", "dwi", "ax", 5, {}), ("ADC (10^-6 mm2/s)", "adc", "ax", 5, {}),
        ("Ax T2 FLAIR FS", "flair", "ax", 5, {}), ("Ax PD/T2 FSE", "t2", "ax", 5, {"_ecos": [("dp", 15), ("t2", 90)]}), ("Ax SWAN", "swi", "ax", 5, {}),
        ("Sag T1 FLAIR", "t1", "sag", 5, {}), ("Ax T1 +C", "t1+", "ax", 5, {})]),
    "rm-nomes-anterior": dict(vol=lambda: cranio(0.6), modalidade="MR", nome="RM NOMES", ident="PL16", exame="RM ENCEFALO", data="20260510", campo=1.5,
                              mesa=(3, 5, -30), protocolo="CRANIO ROTINA",
                              series=[(n, c, p, s, {**x, "_referencia": True} if p == "ax" else x) for n, c, p, s, x in RM_SIEMENS[:7]]),
    # Um paciente com três exames no mesmo dia, cada um com seu laudo, e só a lombar com exame anterior.
    "tres-encefalo": dict(vol=cranio, modalidade="MR", nome="TRES EXAMES", ident="PL10", exame="RM - Cranio (encefalo)", data="20261229", sufixo="A",
                          campo=1.5, series=RM_SIEMENS[:5]),
    "tres-cervical": dict(vol=coluna, modalidade="MR", nome="TRES EXAMES", ident="PL10", exame="RM - Coluna cervical", data="20261229", hora="083000",
                          sufixo="B", campo=1.5, series=COLUNA_SIEMENS),
    "tres-lombar": dict(vol=coluna, modalidade="MR", nome="TRES EXAMES", ident="PL10", exame="RM - Coluna lombar", data="20261229", hora="091500",
                        sufixo="C", campo=1.5, series=COLUNA_SIEMENS),
    "tres-lombar-anterior": dict(vol=coluna, modalidade="MR", nome="TRES EXAMES", ident="PL10", exame="RM COLUNA LOMBO-SACRA", data="20250610", campo=1.5,
                                 series=COLUNA_SIEMENS),
    # O exame mais recente do paciente da TC de crânio é de outra parte do corpo; o de hoje tem o nome da tabela TUSS.
    "tc-torax": dict(vol=coluna, modalidade="CT", nome="TC CRANIO", ident="PL01", exame="TC TORAX", data="20261210", series=[
        ("AX PULMAO", "tc", "ax", 5, {}), ("AX MEDIASTINO", "tc", "ax", 5, {})]),
}
GRANDES = {
    "angio-tc-grande": dict(vol=pescoco, modalidade="CT", nome="ANGIO GRANDE", ident="PL11", exame="ANGIO TC ARTERIAL CERVICAL E INTRACRANIANA",
                            data="20261229", escala=4, series=[
        ("Topograma 0.6 T20s", "tc", "cor", 5, {"_um": True}), ("Cranio 5.0 H31s", "tc", "ax", 5, {"ConvolutionKernel": "H31s"}),
        ("Angio 0.6 H26f", "tc+", "ax", 0.3, IODO), ("Venosa 0.6 H26f", "tc+", "ax", 0.3, IODO), ("Cranio 0.6 H60s", "tc", "ax", 0.3, {"ConvolutionKernel": "H60s"})]),
    "angio-tc-grande-anterior": dict(vol=pescoco, modalidade="CT", nome="ANGIO GRANDE", ident="PL11", exame="ANGIO TC ARTERIAL CERVICAL E INTRACRANIANA",
                                     data="20260610", escala=4, series=[
        ("Cranio 5.0 H31s", "tc", "ax", 5, {"ConvolutionKernel": "H31s"}), ("Angio 0.6 H26f", "tc+", "ax", 0.3, IODO)]),
    "rm-grande": dict(vol=cranio, modalidade="MR", nome="RM GRANDE", ident="PL12", exame="RM ENCEFALO", data="20261229", campo=3, escala=4, series=[
        ("localizer", "t1", "sag", 30, {}), ("ep2d_diff_3scan_trace_p2_TRACEW", "dwi", "ax", 5, {}), ("ep2d_diff_3scan_trace_p2_ADC", "adc", "ax", 5, {}),
        ("t2_space_dark-fluid_sag_p2_iso", "flair", "sag", 1, {}), ("t2_tse_tra_512", "t2", "ax", 5, {}), ("SWI_Images", "swi", "ax", 1.6, {}),
        ("t1_mprage_sag_p2_iso", "t1", "sag", 1, {}), ("t1_mprage_sag_p2_iso_GD", "t1+", "sag", 1, GD)]),
}


def main(argv: list[str]) -> None:
    out, pedidos = argv[0], argv[1:] or list(EXAMES)
    for chave in pedidos:
        exame = dict({**EXAMES, **GRANDES}[chave])
        vol = exame.pop("vol")()
        series = exame.pop("series")
        grava(os.path.join(out, chave), vol, series, **exame)
        print(f"{chave}: {len(series)} séries")


if __name__ == "__main__":
    main(sys.argv[1:])

EOFMW
rm -rf "$RUNNER_TEMP/ex6"; python "$RUNNER_TEMP/mw.py" "$RUNNER_TEMP/ex6" rm-3d-5mm rm-3d-5mm-anterior
open -a "$APP" "$RUNNER_TEMP/ex6"/*/; sleep 4; clicar_isix "Copiar links" >/dev/null; sleep 8
F=t2_tirm_tra_dark-fluid
corte() { cortes | grep -a "^$1" | head -1 | sed 's/.*: *\([0-9]*\) de.*/\1/'; }
vai() { local n; rato clique "$(na_imagem "$1" 64 64)"; sleep 0.8; n=$(corte "$1"); echo "$1 no corte ${n}"; n=$(( $2 - ${n:-0} )); while [ $n -gt 0 ]; do rato tecla 124; n=$((n-1)); done; while [ $n -lt 0 ]; do rato tecla 123; n=$((n+1)); done; sleep 0.8; echo "agora $(corte "$1")"; }
aponta() { rato mover "$(na_imagem "$1" $2 $3)"; sleep 0.5; }
ativa() { rato janelas | grep "camada 0" | grep -v "^ |" | head -1 | cut -c1-70; osascript -e 'tell application "System Events" to tell process "IsiX DICOM Viewer" to get value of attribute "AXTitle" of (value of attribute "AXFocusedWindow")' 2>&1 | cut -c1-80; }
G=t1_mprage_sag_p2_iso_GD; series() { cortes | cut -c1-70; }
abrir PL22261229 3; sleep 6; vai $F 21; aponta $F 41 69; sete 16; sleep 10; mprs
ativa; fotos u1-hoje
echo "== U no MPR"; T="$(agora)"; sete 32 "$CO"; sleep 12; mprs; ordem 8; ativa; series; fotos u1-par; reg "$T" 24
echo "== roda na serie do anterior"; T="$(agora)"; rato rolar @3840,800,1,3; sleep 2; series; fotos u1-roda; reg "$T" 8
echo "== U de novo"; T="$(agora)"; sete 32 "$CO"; sleep 6; mprs; ordem 6; ativa; series; fotos u1-volta; reg "$T" 8
echo "== X"; sete 7 "$CO"; sleep 5; mprs; ordem 4

FIMDOIS
bash "$RAIZ/mac/teste/p2.sh" 2>&1 | grep -v '^0$'
