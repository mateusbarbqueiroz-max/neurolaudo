# Lesões de substância branca no FLAIR (estudo)

**Uso em pesquisa.** Estudo que levou à medida do volume de lesões, como o
LesionQuant do NeuroQuant. Desde 22/12/2026 a medida faz parte do NeuroLaudo
(comando "Lesões no FLAIR", `engine/neurolaudo/lesions/`, Passo 9 do guia), a
pedido do usuário.

## O que é

O WMH-SynthSeg, do FreeSurfer 8.2 (Laso e colaboradores, 2024), é uma rede
neural que segmenta as hiperintensidades de substância branca e as estruturas do
encéfalo em FLAIR de qualquer aparelho, sem ajuste local. Ela devolve o volume das
lesões e um mapa delas.

## O que foi medido (21/11/2026)

**Memória.** O programa original calcula a rede inteira de uma vez e precisou de
mais de 16 GB. Ele derrubou o servidor Linux do GitHub, que tem 16 GB. No Mac do
GitHub, que tem 7 GB, rodou mais de uma hora sem terminar e foi cancelado.

**Versão por fatias** (`engine/scripts/wmh_lowmem.py`). Usa a mesma rede e os
mesmos pesos, mas calcula cada etapa em fatias de poucos cortes. A normalização
interna da rede usa a média e a variância do volume inteiro, calculadas antes,
como na original. Foi conferida contra a rede original em volumes pequenos, onde
a original cabe na memória: o mesmo rótulo em 100 % dos voxels, com diferença só
de arredondamento, em Linux e no Mac.

Conferida também num exame inteiro (o FLAIR 3D do Siemens Prisma abaixo), em
duas partes, porque o original inteiro derrubou o servidor mesmo com memória
extra em disco:

- O programa original, sem mudança, só com a rede trocada pela por fatias: o
  mesmo rótulo em 100 % dos voxels (8.556 voxels de lesão nas duas versões, os
  mesmos; 9,01 mL). Isso confere a leitura, o recorte, o espelhamento e o cálculo
  dos volumes.
- A rede original contra a por fatias num bloco de 128 × 160 × 128 mm do mesmo
  exame, onde a original cabe na memória: o mesmo rótulo em 100 % dos voxels
  (4.535 voxels de lesão nas duas, os mesmos).

Ou seja: os números abaixo são os do WMH-SynthSeg original, não de um erro da
versão por fatias.

| Máquina | Tempo por exame | Memória |
| --- | --- | --- |
| Servidor Linux do GitHub (2 núcleos) | 7 a 8 minutos | 5,7 a 6,5 GB |
| Mac do GitHub (Apple Silicon virtual, 3 núcleos, 7 GB) | cerca de 10 minutos | 5,5 a 5,9 GB |

Os volumes saíram idênticos nas duas máquinas. No Mac novo, com 16 GB e mais
núcleos, deve levar poucos minutos; isso ainda não foi medido.

**O que a rede marca.** Em um voluntário saudável de 47 anos do ON-Harmony
(OpenNeuro ds004712, CC0), a rede marcou 4,4 mL de lesões no FLAIR do aparelho GE
e 9,0 mL no do Siemens, no mesmo mês. Quase tudo são os "caps" periventriculares
em torno dos cornos occipitais e frontais (`docs/lesoes-exemplo.png`, Siemens; em
vermelho, o que a rede marcou). Ou seja: em volumes pequenos, o número depende
muito do aparelho e da sequência, e inclui o que muitos leitores chamariam de
achado fisiológico.

**Repetição em 20 voluntários.** Os mesmos 20 voluntários saudáveis da
volumetria (19 a 50 anos), cada um em 6 aparelhos de 3 T (8 aparelhos no total:
Siemens Prisma e Trio, Philips Achieva e Ingenia, GE MR750 e Premier), e 9 deles
mais 5 vezes no mesmo aparelho. FLAIR 3D de cerca de 1 mm em todos; um voluntário
só tinha FLAIR 2D no GE MR750 e esse exame ficou de fora. Foram 164 exames, cerca
de 6 minutos cada no servidor Linux do GitHub (até 6,9 GB de memória).

| | Volume de lesões |
| --- | --- |
| Nos voluntários saudáveis | mediana 7,3 mL (2,6 a 19,0 mL) |
| Repetição no mesmo aparelho | variação de até ±2,3 mL (95 % das vezes) |
| Repetição em aparelhos diferentes | variação de até ±4,6 mL |

- **Saudável não é zero.** Todos os 20 tiveram pelo menos 2,6 mL. Os de 35 a
  50 anos ficaram, em média por pessoa, entre 7 e 16 mL; os de 19 a 29 anos,
  entre 3 e 8 mL.
- **O aparelho pesa.** Na média, cada aparelho desloca o volume entre −1,3 mL
  (GE MR750) e +1,3 mL (GE Premier). Na mesma pessoa, o volume chegou a dobrar
  de um aparelho para outro: 5,0 mL no Philips Achieva e 11,6 mL no Philips
  Ingenia, no mesmo voluntário de 25 anos.
- **Mudança pequena não aparece.** Uma lesão nova de esclerose múltipla costuma
  ter bem menos de 1 mL (uma esfera de 1 cm tem 0,5 mL). Mudanças desse tamanho
  ficam dentro da variação da própria medida, mesmo no mesmo aparelho. O volume
  total não substitui a comparação lesão a lesão.

O volume é a soma das probabilidades que a rede dá a cada voxel, como no
programa original. Contar só os voxels rotulados como lesão dá quase o mesmo
(mediana 6,9 mL; limites ±2,3 e ±4,6 mL).

## O que não dá para conferir daqui

- **Acurácia contra lesões marcadas à mão.** Correção de 22/12/2026: o banco do
  desafio MICCAI WMH 2017 (FLAIR com lesões marcadas por especialistas) parece não
  exigir mais termo assinado. Pela busca na web, o desafio foi encerrado e os dados
  estão em https://doi.org/10.34894/AECRSD, com licença CC BY-NC 4.0 (uso não
  comercial). A página oficial não abre desta sessão: falta confirmar nela.
- **Pacientes.** Os voluntários do ON-Harmony são jovens e saudáveis. Não há aqui
  exames com esclerose múltipla ou microangiopatia de verdade.

## No NeuroLaudo (22/12/2026)

O instalador do motor (`mac/instalar-volumetria.sh`) baixa o PyTorch 2.5.1, o
código da rede e os pesos do servidor do grupo que a fez, conferidos por soma
SHA-256. O motor roda a versão por fatias em outro processo, leva as lesões para a
grade do FLAIR (mapa corte a corte), grava um relatório de uma página e compara
com o exame anterior do mesmo paciente medido no mesmo Mac, com os limites acima
(±2,3 mL quando a aquisição é a mesma; ±4,6 mL quando muda).

Conferido no servidor Linux do GitHub (`lesoes.yml -f etapa=motor`): o instalador
levou 2 min 42 s e ocupa 3,5 GB; o FLAIR do Siemens Prisma deu 9,0 mL em 16 focos,
o mesmo do estudo, em 4 min 44 s, com 5,9 GB de memória. O mesmo exame medido duas
vezes como dois exames do mesmo paciente ficou dentro da repetição (0,0 mL).

## O que falta decidir

- Se vale validar a acurácia com o banco do desafio WMH (ver a correção acima).

## Como repetir

No GitHub, aba Actions, fluxo "Lesões no FLAIR (estudo)": `etapa=viabilidade`
(dois exames, em Linux e no Mac), `etapa=repeticao` (20 voluntários) ou
`etapa=original` (conferência com o programa original num exame inteiro) ou
`etapa=motor` (instalador e comando do NeuroLaudo, em Linux e no Mac). Os
resultados ficam na versão `teste-lesoes` do repositório.
