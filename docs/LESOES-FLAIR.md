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

## Acurácia contra a marcação manual (23/12/2026)

Banco do desafio MICCAI WMH 2017 (https://doi.org/10.34894/AECRSD, CC BY-NC 4.0,
download aberto): FLAIR com hiperintensidades marcadas por especialistas, em Utrecht,
Amsterdã e Singapura. As imagens não são republicadas aqui, só os números.

**A rede sozinha marca demais.** Em exames com menos de 5 mL na marcação manual, ela
passou de 10 mL em 49 de 60. O excesso é tênue (sinal de 1,15 a 1,35 vez o
do encéfalo; as lesões de verdade, de 1,5 a 2 vezes) e a posição do mapa está certa
(nenhum deslocamento melhora a concordância).

**Sinal mínimo.** Só conta o que a rede marcou e tem pelo menos 1,3 vez o sinal
mediano da substância branca normal do próprio exame (a que a rede rotulou). O valor
foi escolhido em 53 dos 60 exames de treino (os outros 7 o servidor dos dados não
entregou) e conferido nos 110 de teste, que não entraram na escolha:

| 110 exames de teste | Rede sozinha | Com sinal mínimo de 1,3 |
| --- | --- | --- |
| Erro absoluto mediano do volume | 9,4 mL | 2,8 mL |
| Diferença mediana (medido − manual) | +8,2 mL | −0,4 mL |
| Limites de 95 % da diferença | −30,6 a +44,6 mL | −39,8 a +32,4 mL |
| Correlação | 0,58 | 0,65 |
| Concordância do contorno (Dice mediano) | 0,40 | 0,60 |
| Menos de 5 mL no manual e mais de 10 mL medidos | 32 de 41 | 0 de 41 |

- 74 % dos volumes erraram até 5 mL.
- **Muita lesão sai a menos.** Acima de 15 mL no manual, a diferença mediana foi de
  −6,4 mL (163 exames). O pior caso, de 195 mL, mediu 14,6 mL; ele pesa muito nos
  limites de 95 % e na correlação. O relatório avisa a partir de 10 mL medidos.
- **Pouca lesão:** o volume fica perto (de −1,9 a +4,9 mL em 90 % dos casos), mas o
  contorno coincide pouco (Dice 0,40).
- **O aparelho pesa.** O melhor valor vai de 1,2 (Singapura) a 1,4 (Utrecht e
  Amsterdã GE 3 T); 1,3 é um meio-termo.
- Entre dois especialistas, o Dice é de cerca de 0,81.
- **A escolha de 1,3 é estável.** Sorteando no lugar dos 7 exames que faltaram outros parecidos, 1,3 venceu sempre;
  sorteando de novo os 60 de treino, venceu em 95 % das vezes (o resto foi quase todo 1,2 ou 1,4).

## Referência e repetição com o sinal mínimo (23/12/2026)

Os mesmos 164 exames de 20 voluntários da tabela acima, medidos com a função que o
NeuroLaudo usa. **Estes números substituem os da tabela de 21/11/2026.**

| | Com sinal mínimo de 1,3 |
| --- | --- |
| Voluntários saudáveis | mediana 0,6 mL (0 a 6,3 mL; 95 % até 3,3 mL) |
| Mesmo aparelho | ±0,3 mL em média, mas cresce com o volume |
| Aparelhos diferentes | ±1,7 mL em média, mas cresce com o volume |

Por crescer com o volume, a comparação usa um limite proporcional ao maior dos dois
volumes: 40 % (mínimo 0,5 mL) na mesma aquisição, que cobre os 135 pares medidos, e
80 % (mínimo 1 mL) quando a aquisição muda, que cobre 97 % dos 295 pares. Entre
aparelhos, só uma mudança muito grande aparece.

## O que não dá para conferir daqui

- **Esclerose múltipla.** O banco do desafio WMH é de microangiopatia; os
  voluntários do ON-Harmony são saudáveis. Nada foi conferido em esclerose múltipla.
- **Repetição em pacientes.** Os limites de repetição vêm de pessoas com até cerca
  de 6 mL. Para mais do que isso, a proporção é uma extrapolação.

## No NeuroLaudo (22/12/2026)

O instalador do motor (`mac/instalar-volumetria.sh`) baixa o PyTorch 2.5.1, o
código da rede e os pesos do servidor do grupo que a fez, conferidos por soma
SHA-256. O motor roda a versão por fatias em outro processo, leva as lesões para a
grade do FLAIR (mapa corte a corte), grava um relatório de uma página e compara
com o exame anterior do mesmo paciente medido no mesmo Mac, com os limites
proporcionais acima.

Conferido no servidor Linux do GitHub (`lesoes.yml -f etapa=motor`): o instalador
(antes do sinal mínimo) levou 2 min 42 s e ocupa 3,5 GB; o FLAIR do Siemens Prisma deu 9,0 mL em 16 focos,
o mesmo do estudo, em 4 min 44 s, com 5,9 GB de memória. O mesmo exame medido duas
vezes como dois exames do mesmo paciente ficou dentro da repetição (0,0 mL).

Repetido em 23/12/2026 já com o sinal mínimo, no servidor Linux: o mesmo FLAIR deu 0,6 mL em 8 focos, em 3 min 23 s,
com 5,9 GB, e a comparação do exame com ele mesmo ficou dentro da repetição. No servidor Mac do
GitHub (7 GB), instalado do zero: os mesmos 0,6 mL em 8 focos, em cerca de 9 minutos, com 5,1 GB.

Dentro do IsiX 6.1.8 (`isix.yml`, fantoma de FLAIR e rede de mentira): o comando rodou, gravou o relatório e o mapa,
comparou com o exame anterior e pôs a frase no texto para o laudo.

## Como repetir

No GitHub, aba Actions, fluxo "Lesões no FLAIR (estudo)": `etapa=viabilidade`
(dois exames, em Linux e no Mac), `etapa=repeticao` (20 voluntários) ou
`etapa=original` (conferência com o programa original num exame inteiro) ou
`etapa=motor` (instalador e comando do NeuroLaudo, em Linux e no Mac). Os
resultados ficam na versão `teste-lesoes` do repositório.

A acurácia repete-se no fluxo "Acurácia das lesões no FLAIR" (`acuracia-lesoes.yml -f etapa=completo`,
`-f partes=[6,12]` para só alguns grupos).
