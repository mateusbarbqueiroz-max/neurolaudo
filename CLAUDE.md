# NeuroLaudo

Ferramentas de neurorradiologia sobre o IsiX DICOM Viewer, derivado aberto do
Horos/OsiriX. Plano aprovado em `docs/PLANO.md`.

## Quem usa e como falar

- O usuário é neurorradiologista e não programa. Fala português do Brasil.
  Explique sem jargão de programação; termos médicos estão liberados.
- O trabalho é só pela nuvem, com compilação nos servidores Mac do GitHub. O Mac do usuário (Apple Silicon, 16 GB ou
  mais, sem Xcode) chega por volta de 4 de janeiro de 2027. Em dezembro ele testou em um Mac Intel emprestado (macOS 15),
  com o IsiX **em português**: escrever os nomes dos menus em português (**Plug-ins > Banco de dados**).
- Não peça ao usuário para instalar ou testar nada no Mac; registre em `docs/PENDENCIAS.md`.
- Repositório: `mateusbarbqueiroz-max/neurolaudo`, público.
- Para diagnóstico ele usa o OsiriX MD, que é certificado. O IsiX e o NeuroLaudo
  são apoio, sem certificação.
- Ele lauda com **dois monitores**. De fábrica o IsiX põe a lista em um (o do laudo, provavelmente) e as imagens no outro.
- Ele lauda por ditado de voz no Laudite (máscaras e frases prontas). O NeuroLaudo
  entrega texto para colar no laudo; não substitui o Laudite.

## Regras

- Nenhum exame real de paciente nesta sessão nem no repositório. Testes com o
  fantoma (`engine/scripts/make_phantom.py`) e com dados públicos. Capturas de
  tela só do fantoma.
- Sem engenharia reversa do OsiriX MD (fechado e proprietário).
- Resultados de volumetria rotulados "uso em pesquisa, não validado para diagnóstico".
- Trabalho direto no ramo principal, sem pull requests.
- Dizer sempre o que foi verificado e o que não foi. Código de macOS só conta
  como verificado depois de compilar no servidor Mac.
- O usuário tem limite de uso: ser econômico, evitar leituras longas repetidas.

## Estrutura

- `docs/PLANO.md`: plano aprovado. `docs/FATOS-ISIX.md`: fatos lidos do código
  do IsiX. `docs/GUIA-INSTALACAO.md`: guia do usuário. `docs/ATALHOS.md` e `docs/atalhos.pdf` (feito de
  `docs/atalhos.html` pelo Chromium, em uma página; o `.gitignore` recusa PDF, usar `git add -f`): as teclas.
  `docs/ANALISE-PLANTAO.md`: o que se viu usando o IsiX como em um plantão de 60 exames, o que mudou e as ideias que ficaram.
- `plugin/`: complemento `.isixplugin` em Swift.
  - `NeuroLaudo/Sources/Core`: cálculo puro, sem IsiX nem AppKit.
  - `NeuroLaudo/Sources/Glue`: usa o IsiXPluginKit; sem telas.
  - `NeuroLaudo/Sources/UI`: telas em AppKit; só compila em macOS.
  - A lista de ações e teclas é uma só, `Core/Palette.swift`: a mesma letra vale com N, com ⌃⌥ e no painel (e, com a opção ligada,
    ⌃⌥ com outro programa na frente: `Core/GlobalKeys.swift` e `UI/GlobalKeyListener.swift`). Ação nova entra
    ali, em `Glue/DailyCommands.swift`, em `Glue/HelpText.swift`, no guia e na folha de teclas.
  - Nome da série: o do kit (`seriesDescription`) é o do protocolo do aparelho, muitas vezes igual em todas; o verdadeiro vem do arquivo
    (`Glue/HeaderReader.swift`). Série que o IsiX guarda em partes (ecos): `Glue/SeriesParts.swift`. Exame sintético `rm-nomes`.
  - De que exame um comando fala: `examViewer` e `roles` (`Glue/DailyCommands.swift`), nunca a janela da frente, que pode ser a do anterior.
    Um segundo toque de K, U, X, P ou Z antes de se ver o resultado do primeiro não vale (`isRepeatedKey`, `keyAge`); exame que chega com
    outro paciente na tela espera (`AutoOpen.behind`), e também com um aviso do IsiX à espera de resposta (`AutoOpen.whenAnswered`): até
    lá o IsiX não arruma janelas. Nome do paciente só na tela: nunca em erro, registro ou cópia. Testes: `FlowTests`.
  - Um exame reaberto logo depois de fechado chega pela série da miniatura que ficou selecionada na lista: isso não é escolha do usuário,
    a não ser que ele tenha clicado nela (`AutoOpen.leftSelected`, `seriesClickedAt`).
  - Abrir séries sempre dentro de `AutoOpen.quietly` (sem as arrumações do IsiX e sem as teclas do atalho apertadas) e arrumar
    uma vez no fim. `Glue/ScreenMemory.swift` guarda o que saiu da tela, para as teclas U e N Z.
  - A tecla G: `Core/SmartMeasure.swift` diz que medida é e se as linhas completam ou refazem uma lesão já medida (`completes`,
    `MeasurePlace`); `Glue/MeasureCommand.swift` junta as marcas de todas as janelas do exame e do MPR (`Scene`, `Drawing`). O MPR
    não deixa dar nome às marcas: `ViewerMeasures` guarda os nomes na memória. O nome diz o papel da marca ("Área medida", "Lado
    contralateral"): a ordem em que o IsiX as lista muda a cada clique. Áreas só copiam o valor; não entram no texto do exame.
    G mede uma lesão por vez: o que é dela (`LesionResult`, `passThrough`), o que foi escolhido (`isChoice`: duas marcas selecionadas na
    mesma imagem) e o que fica de fora, que sempre sai no aviso (`leftOut`). Nunca deixar uma linha de fora calado. Testes: `MeasureSafetyTests`.
  - A tecla R, níveis da coluna: `Core/SpineLevels.swift` (nomes, nível de um corte, disco esquecido), `Glue/LevelMarker.swift` (cliques,
    teclas e textos, na série e no MPR) e `UI/ImageLabelPainter.swift` (escreve por cima da imagem). Não usa marcas do IsiX. As distâncias e
    inclinações habituais dos discos (`DiscLevel`) vêm de colunas reais públicas: mudá-las exige medir de novo (`docs/ANALISE-PLANTAO.md`). Os níveis
    só valem entre séries com o mesmo referencial (campo 0020,0052). O exame sintético `rm-lombar-curva` tem lordose e o axial em
    blocos inclinados, como os de verdade; `Glue/TiltedSlices.swift` faz T1 e T2 rolarem juntos entre esses blocos, e
    `Glue/PlaceKeeper.swift`, a série que entra em uma janela abrir onde se estava naquele plano (o lugar da própria janela, o das
    outras do exame, o último visto). `rm-coluna-partes` e o anterior dele têm o axial em dois blocos, com nomes e limites diferentes.
    `rm-lombar-curva-anterior` é o mesmo paciente meses antes, com outras inclinações: a tecla U
    acerta o bloco e o corte por `Core/SlicePlanes.swift` (`twins`; entre blocos e um axial reto, `pairs`), e `followBlocks` os mantém ao rolar.
  - As reformatações da GE começam por uma imagem de referência em outro plano: usar `SlicePlanes.stack` e olhar o plano no meio da série,
    nunca na primeira imagem. Testes: `ReferenceImageTests`.
  - Na coluna, a leitura é na série adquirida, e não no 3D nem na reformatação dele, mesmo que cubra mais (`isVolumetric`, `SeriesChoice.isThick`);
    o mesmo ao escolher a série do anterior (`PriorStudies.counterpart`). Mudar isso exige medir de novo nos exames reais (`docs/ANALISE-PLANTAO.md`).
  - Em um exame que acaba de abrir, o corte em que o IsiX pôs cada série não é escolha de ninguém (`ArrangedExam.atStart`): as sagitais vão
    para o meio, mesmo que só carreguem depois. O localizador que dá a janela não diz onde se lia (`PlaceKeeper.ignore`).
  - Tecla U com o MPR na frente: `underCross` leva a série de onde ele veio ao corte da cruz; na volta, o MPR fica na frente (`coveredReconstruction`).
    No crânio, com cortes finos nos dois exames, entra também o MPR do anterior (`joinPlanes`, `Glue/PairedPlanes.swift`), da mesma sequência ou da
    que se encaixa com ela (`VolumeChoice.twin`: T1 com e sem contraste, e o aviso diz qual o tem; TC com qualquer filtro). `Core/RigidMatch.swift`
    encaixa os dois volumes (na TC, o que está abaixo do ar conta como ar) e `Core/PlaneLink.swift` leva cruz, planos, zoom e corte grosso de um ao
    outro. O limite de concordância (0,6; 0,55 entre T1 com e sem contraste) foi medido em exames reais (`docs/ANALISE-PLANTAO.md`): na dúvida, só as
    séries. Pescoço e coluna, nunca. Exames sintéticos `rm-3d`, `rm-3d-gd` e os anteriores deles.
  - Tecla Y (`Glue/PointedPlanes.swift`): MPR com a cruz no ponto do ponteiro (`desk.pointed`); de uma série grossa, sai da melhor fina do exame
    (`Core/VolumeChoice.swift`), que entra atrás da que se lê, sem mudar a arrumação (`opening(behind:)`). As teclas do MPR não vêm do kit:
    `handleReconstructionKey`. O painel fixo, com o MPR na frente, arruma as séries por trás dele (`behindPlanes`). O MPR cuja janela passa a
    outra série fica sem dono, e o IsiX não o fecha nem com o exame: `closeLostPlanes`. Com o gantry inclinado, o IsiX pergunta se corrige
    antes de abrir o MPR; sem a correção ele sai torto, e o complemento o fecha e avisa (`PairedPlanes.isTilted`, `closeUncorrected`). Fechar um MPR
    logo depois de abrir só por `closePlanes`: antes da volta seguinte do programa, o IsiX o reabre vazio. Exames sintéticos de TC de crânio:
    `tc-3d`, `tc-gantry-fina` e os anteriores deles.
  - Tecla U sem a mesma sequência no anterior: a mais parecida do mesmo plano (`PriorStudies.closest`) ou a primeira que os dois têm; o aviso
    diz (`Plan.lacking`, `instead`). Com o anterior ainda chegando, só a equivalente serve.
  - Tecla U, nível no exame anterior. Encéfalo: `Core/LevelMatch.swift` (conteúdo dos cortes; série com menos de 7 cm de altura também
    procura a cabeça no plano; nas outras, também o ângulo entre os cortes dos dois exames, `LevelFit.tilt`. Com o gantry inclinado cada
    corte anda no plano da imagem, `LevelStack.shear`; exame sintético `tc-gantry` e o anterior dele). Coluna: `Glue/SpineShift.swift` e `Core/SagittalMatch.swift` (os sagitais dos dois exames, lidos dos
    arquivos por `Core/DicomReader.swift` e `Core/PlacedSlice.swift`, sem compressão, em JPEG sem perda, `Core/LosslessJPEG.swift`, ou em JPEG 2000,
    lido pelo macOS em 256 tons, `Core/JPEG2000.swift` e `Glue/SystemImages.swift`). Com dúvida, o aviso diz "aproximado".
  - Coluna com o axial em partes: `Core/SeriesChoice.swift` (as partes, e a tecla K que passa de uma à outra).
  - Contraste na técnica: `Core/Technique.swift` e `SeriesClassifier` (nomes, agente, via, dose). Se se contradizem, "___" e um aviso.
  - Lado contralateral: `Core/HeadAxis.swift` (eixo de simetria do corte); a unidade do ADC vem da série inteira (`quantity`).
  - Essas contas foram acertadas em exames reais públicos (Imaging Data Commons: índice no pacote `idc-index-data` do PyPI, arquivos no S3 pelo
    `series_aws_url` dele). Mudá-las exige medir de novo; os números e os limites estão em `docs/ANALISE-PLANTAO.md`.
  - `Glue/PriorSearch.swift` pergunta aos servidores do IsiX pelo exame anterior; quem o traz é o link `Retrieve` sem `then=Open`.
  - Que exame serve de anterior: `PriorStudies` (`Core/HangingProtocol.swift`) e `StudyRegion.canMatch`. O nome TUSS que só lista
    opções ("Coluna cervical ou dorsal ou lombar") é resolvido pelas séries: em Glue, usar `CompareCommand.info`, não `StudyInfo(…)`.
  - Ao concluir, `nextToReport` (`Glue/DailyCommands.swift`) marca na lista do IsiX o próximo por laudar; por onde ela é percorrida
    e o que não conta: `Core/ExamList.swift` e `PriorStudies.isOld`. Com a busca automática do IsiX (`AutomaticFetch`), nada se abre sozinho.
  - `Glue/Presenting.swift`: o que as telas precisam fazer (avisos, painéis, `DeskManaging` para as janelas), com versões
    silenciosas para os testes; `UI/AppKitDesk.swift` faz isso no Mac com os comandos de menu do IsiX.
  - Mais de um monitor: `Core/PairRoom.swift` diz onde fica o par do U (nunca embaixo do laudo, se há outro monitor de imagens; em um só, em
    pé, um em cima do outro). Ao arrumar, o macOS (com atraso) e o IsiX passam a vez a outra
    janela, e a tecla seguinte valeria para ela: `hold`, `becameKey` e `keepTurn` (`AppKitDesk`, `Core/LeadWindow.swift`) a devolvem à
    série que se lia, também com o Laudite na frente. Fatos em `docs/FATOS-ISIX.md`, "Mais de um monitor".
  - O laudo em um dos monitores: o IsiX traz todas as janelas para a frente a cada clique, e `Core/ReportScreen.swift` diz quais voltam
    para baixo dele (só muda o monitor em que se clicou). Avisos e painéis saem no monitor das imagens (`AppKitDesk.noticeScreen`), e cada
    painel guarda o lugar em que foi deixado, um para cada conjunto de monitores (`Core/PanelPlace.swift`). Com o laudo em tela cheia, uma
    janela invisível do complemento (`HiddenList`, `castAnchor`) impede o macOS de trocá-la pela lista. O clique em uma janela que o macOS
    já dava por ativa não valia (`clearOldTurns`). Nos testes,
    `rato avista PROGRAMA [janela]` diz quanto da janela está à vista.
  - `SDK/`: kit do IsiX 6.2.2 (`kit.yml` busca um mais novo). Não editar. Trocar o kit pode exigir um IsiX mais novo:
    ajustar `MINIMA` em `mac/instalar.sh`.
  - `LinuxCheck/`: imitação do kit, só para conferir e testar em Linux.
  - `script/`, `Config/`, `NeuroLaudo.xcodeproj`: do modelo de plugin do IsiX. Permissão nova do kit em `Config/Info.plist` também entra na
    lista de `script/verify_bundle.py`; sem isso a compilação no Mac falha no fim.
- `engine/`: motor em Python.
  - `neurolaudo/volumetry/`: `pipeline.py` (recorte, SynthSeg, normas), `norms.py`,
    `report.py` e `overlay.py` (páginas), `volume.py` (NIfTI), `tables.py`, `cli.py`,
    `history.py` (histórico local e comparação com o exame anterior), `compare_report.py` (página dela). Sem percentis abaixo de 20 anos
    e com aviso acima de 86: a amostra de referência termina ali. A idade é comparada com uma casa decimal.
    `data/repeticao.json`: limite de repetição medido por `volumetria.yml -f onde=repeticao`; `data/repeticao-idade.json`: quanto ele cresce
    a partir de 60 anos (`-f onde=repeticao-idade`).
  - `tests/fakes/`: segmentador de mentira no lugar do SynthSeg.
  - `scripts/`: fantomas (`make_phantom.py`, `--rm`, `--t1`; `to_jpeg2000.py` os comprime), validação e diagnóstico da volumetria.
- `mac/`: scripts para o Mac do usuário (`instalar.sh`, `botao-pacs.sh`, `instalar-volumetria.sh`, `conferir-pacs.sh`: compara os
  servidores do OsiriX e do IsiX e testa a ligação; com `copiar`, leva os do OsiriX para o IsiX, e `desfazer` volta; a saída tem endereços
  do hospital e nunca entra no repositório).
  `mac/teste/`: a mesa de leitura, para usar o IsiX do servidor Mac passo a passo, com telas e registro (`mesa.sh` manda um
  passo e espera a resposta; `passos.sh` e `ui.sh` têm os comandos (clicar em um ponto da imagem: `na_imagem`; em que corte está cada janela: `cortes`), entre eles
  `plantao`, que lê vários exames seguidos pelo teclado e mede os tempos; exames sintéticos de `engine/scripts/make_worklist.py`).
  O servidor só tem uma tela: `segunda_tela [retina] LARGURA ALTURA` liga outra, virtual (`tela.m`; `retina 1512 982` é a de um MacBook), e
  `monitores.sh` é a etapa de dois monitores e da tela Retina.
- `docs/VOLUMETRIA.md`: como a volumetria funciona, o que foi medido e o que falta conferir.
- `docs/LESOES-FLAIR.md`: lesões no FLAIR (WMH-SynthSeg). O original passa de 16 GB; `engine/neurolaudo/lesions/wmh.py`
  calcula a mesma rede por fatias (cerca de 6 GB); `lesions/pipeline.py` faz relatório, mapa e comparação.
  No complemento, o comando usa o caminho da volumetria (`EngineAnalysis` em `Volumetry.swift`).
  `lesoes.yml -f etapa=motor`: instalador e comando de verdade em Linux e no Mac.
  Só conta lesão com sinal de 1,3 vez a substância branca normal (`SIGNAL_LIMIT`), escolhido e conferido por
  `acuracia-lesoes.yml`. Mudar isso exige refazer a acurácia e `lesoes.yml -f etapa=repeticao` (referência e repetição).

## Comandos

- Testes do complemento em Linux: `cd plugin && swift test`.
- Testes do motor: `cd engine && python -m pytest -q`.
- Compilar o complemento: só em macOS, `plugin/script/build.sh --configuration Release`. A versão é a data em que foi publicado (2027.1.1):
  `plugin.yml` a escreve ao compilar; no repositório fica 0.1.0.
- Acionar testes no GitHub: `gh workflow run ARQUIVO.yml --ref main [-f chave=valor]` (sem `--ref` falha).
  `mesa.yml`: abre a mesa de leitura (até 170 min; termina após 25 min sem passo; não empurrar o complemento para `main` durante).
  Com `-f limpo=sim`, um Mac sem IsiX nem NeuroLaudo, para ensaiar o guia: `guia` lista os comandos dele e `no_terminal N` roda um no
  Terminal de verdade. Para ver onde o IsiX gasta o tempo: `sudo sample` (sem `sudo` o macOS recusa).
  `isix.yml`: complemento dentro do IsiX (cada `conferir` vira uma linha de `conferencias.txt`, e o último passo falha se
  alguma não passou; roda sozinho toda segunda, com o IsiX mais novo; ver a
  última rodada antes de mexer no complemento); `-f etapa=hematoma`, `coluna`, `avisos` ou `monitores` roda só essa parte. `volumetria.yml -f onde=linux|miniatura|ambos|diagnostico|repeticao`:
  segmentação de verdade em exames públicos.
- Ler o resultado: `gh api repos/DONO/REPO/actions/runs/ID/jobs` (passos), `.../actions/jobs/ID/logs`
  (registro) e os arquivos das versões `teste-isix` e `teste-volumetria` (baixar com `curl`).

## Armadilhas já encontradas

- A sessão em nuvem não cria repositórios no GitHub; o usuário cria.
- O site swift.org não é acessível daqui. Compilador Swift para Linux:
  `https://github.com/swiftwasm/swift/releases/download/swift-wasm-5.10.0-RELEASE/swift-wasm-5.10.0-RELEASE-ubuntu22.04_x86_64.tar.gz`
  (descompactar e pôr `usr/bin` no PATH).
- `switch` sobre um enum do kit (`IsiXViewerInput.Kind`, `IsiXMPREvent`, `IsiXEvent`) precisa de `default`: o Linux aceita sem, o Mac não.
- O Swift trava ("unable to type-check") em conta longa numa linha só ou em lista de tuplas com contas: separar, com o tipo escrito.
- XCTest em Linux aborta com classe de teste `@MainActor`. Usar
  `MainActor.assumeIsolated`, como em `plugin/Tests/NeuroLaudoTests/GlueTests.swift`.
- Membros com "stub" no nome só existem na imitação do kit. O código em
  `plugin/NeuroLaudo/Sources` não pode usá-los:
  `grep -rn stub plugin/NeuroLaudo/Sources` deve voltar vazio.
- O banco de dados do kit tem versões síncrona e assíncrona com o mesmo nome;
  em função síncrona o Swift escolhe a síncrona.
- O kit foi compilado com Swift 6.4.2 e a interface usa a sintaxe `Módulo::Tipo`;
  o servidor Mac precisa de um Xcode recente para lê-la.
- O projeto Xcode usa pasta sincronizada: arquivos `.swift` dentro de
  `plugin/NeuroLaudo/` entram no alvo sem editar o projeto.
- O Mac compila em Swift 6 (erros de concorrência são erros). Em Linux o Swift 5.10 só avisa: ler os
  avisos de `swift build`. `weak self` dentro de fecho aninhado não passa; usar um fecho
  `@MainActor @Sendable` como em `NeuroLaudoPlugin.startVolumetry`. Avisos de `URL` não `Sendable`
  só existem em Linux.
- Nesta sessão `sleep` longo em primeiro plano é bloqueado e o GraphQL do GitHub não funciona
  (`gh release view`, `gh run view`): usar a API REST.
- Volumetria, medido em 16/11/2026 (detalhes em `docs/VOLUMETRIA.md`):
  - O `mri_synthseg` da instalação mínima precisa de `--noaddctab`. A opção `--qc` muda os volumes e
    estoura a memória: fica desligada.
  - O SynthStrip (PyTorch) não roda em Apple Silicon em tempo razoável: saiu do motor. O recorte é
    feito em dois passos (`volume.head_box`, depois `volume.brain_box`).
  - Qualquer mudança no recorte muda os volumes das estruturas pequenas em 1 a 3 % (ruído do
    SynthSeg). Mexer no recorte exige rodar de novo `volumetria.yml -f onde=linux` e comparar.
  - Em Linux, sem oneDNN e com 4 núcleos, o TensorFlow faz um pedido grande de memória que o Linux
    recusa (bad_alloc) embora use só 7 GB: os testes ligam `vm.overcommit_memory=1`. O macOS não recusa.
  - O servidor Mac do GitHub tem 7 GB: o exame inteiro não cabe; lá só se testa o recorte de 12 cm.
  - A biblioteca `surfa` só existe em código-fonte: a versão compilada para Mac fica na versão `motor`
    do repositório, publicada pelo próprio teste.
  - O IsiX abre a série nova no mesmo corte (posição) em que a série de origem está.
- IsiX 6.0.4 em diante abre sozinho o exame de um link com `then=Open` e aceita `ServerName`
  em qualquer caixa (`docs/FATOS-ISIX.md`). A API do GitHub não alcança o repositório do autor
  (nem para ler o pedido 48): ler a página pública com o agente web-fetch e o código com `git fetch`
  em `/home/user/refs/isix`.
- IsiX 6.0.7 separou os links (`-LinkSchemeSupport YES`) da porta de comandos (`httpXMLRPCServer`);
  sem os links ligados, o primeiro link abre a pergunta "Should I activate it now?".
- Servidor Mac do GitHub (macOS 27): o `kickstart` do compartilhamento de tela trava, então não dá para
  o usuário usar o Mac remoto. A gravação `screencapture -V` sai sem as janelas de imagem do IsiX; o
  vídeo do teste é feito de uma captura por segundo. A tela tem 1024 x 768.
- Arquivo vazio derruba `gh release upload` de todos os arquivos; artefatos do GitHub não chegam a esta
  sessão (`republicar.yml` os copia para uma versão de teste).
- AppleScript do teste: `repeat with e in (entire contents of window ...)` não acha nada (o erro some
  no `try`); ler a lista antes, `set todos to (get entire contents of window ...)`, como no ASPECTS de `isix.yml`.
- O GitHub dá um `xcode-27` por vez: um segundo teste na fila é cancelado em 15 min. Disparar um depois do outro. Quando ele não vem,
  `-f maquina=macos-26-intel` costuma abrir em segundos, também dois ao mesmo tempo (`plugin.yml`, `mesa.yml` e `isix.yml`;
  umas quatro vezes mais lento: não serve para medir tempos, e o `isix.yml` ali triplica as esperas, `ESPERA` em `mac/teste/ui.sh`).
- No Mac Intel do GitHub o serviço de ícones do macOS cai e trava o IsiX ao abrir: `sem_icones` em `mac/teste/ui.sh`.
- O IsiX dos testes não pode ser aberto com `-hideListenerError YES`: é o "modo servidor", que esconde a lista de exames ao abrir.
  Abrir com `-CheckHorosUpdates NO`: senão a pergunta da primeira abertura desliga todos os menus e quase tudo falha.
- O bash do macOS é o 3.2: `$nome` colado a uma letra com acento dá "unbound variable"; escrever `${nome}`.
- Botão do PACS sem hospital: `engine/scripts/fake_pacs.py` é um PACS de teste (C-FIND com número
  de imagens, C-MOVE); `isix.yml` o usa com um link no formato do hospital.
- O matplotlib desta sessão tem configuração própria (fonte Inter, letras sem ajuste à grade de pontos): as páginas fixam as duas coisas
  para saírem iguais em qualquer máquina, e os testes usam a configuração de fábrica. Depois de empurrar, ler também o `testes.yml`.
