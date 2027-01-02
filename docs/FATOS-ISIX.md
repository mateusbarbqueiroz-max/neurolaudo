# Fatos sobre o IsiX DICOM Viewer (lidos do código-fonte)

Levantado em 15/11/2026 no commit `3e24831` (ramo `horos`, 13/11/2026) de
`github.com/ThalesMMS/IsiX-DICOM-Viewer-macOS` e no commit `c963675` de
`github.com/ThalesMMS/IsiXPluginTemplate`. Conferir de novo quando o IsiX mudar
de versão: ele muda quase todo dia.

## Identidade

| Item | Valor | Onde |
| --- | --- | --- |
| Nome do aplicativo | `IsiX DICOM Viewer.app` | `script/build_release.sh` |
| Identificador (versão do GitHub) | `thalesmms.isis.workstation` | `Horos/Horos.xcconfig` |
| Preferências | domínio = identificador acima | `UserDefaults` padrão |
| Pasta de plugins | `~/Library/Application Support/IsiX/Plugins` | `SDK/README.md` |
| AE Title padrão | nome do computador (até 16 letras) ou `ISIX` | `DefaultPreferencesTests.swift` |
| Porta DICOM padrão | 11112 | `RemoteDataNodeIdentifier.swift` |

## Links `osirix://` e `horos://`

- `Horos/Info.plist` registra **os dois** esquemas (`horos` e `osirix`).
- Tratamento em `Horos/Sources/ExternalRequestHandler.swift`.
- Se o suporte a URL estiver desligado (preferência `httpXMLRPCServer`, padrão
  desligado), o clique mostra um aviso com o botão **"Activate & Restart"**.
  O mesmo ajuste fica em Settings > Listener. Porta XML-RPC:
  `httpXMLRPCServerPort`, padrão 8080.
- Comandos aceitos, sem diferenciar maiúsculas
  (`Modules/IsiXHTTPServer/Sources/XMLRPCMethodTable.swift`):

| Comando | Parâmetros |
| --- | --- |
| `DownloadURL` | `URL` (arquivo .dcm, .zip ou WADO), `Display` (opcional; exige WADO com `studyUID`) |
| `DisplayStudy` | `PatientID`, `StudyInstanceUID`, `AccessionNumber`, `StudyID` |
| `DisplaySeries` | `PatientID`, `SeriesInstanceUID` |
| `FindObject` / `DBWindowFind` | `request`, `table`, `execute` |
| `Retrieve` | `serverName`, `filterKey`, `filterValue` |
| `CMove` | `accessionNumber`, `server` |
| `CloseAllWindows` | nenhum |
| `Close2DViewerWithSeriesUID` / `Close2DViewerWithStudyUID` | `uid` |
| `GetDisplayed2DViewerSeries` / `GetDisplayed2DViewerStudies` | nenhum |
| `DisplayStudyListByPatientName` / `DisplayStudyListByPatientId` | `PatientName` / `PatientID` |
| `SelectAlbum` | `name` |
| `OpenDB` | `path` |
| `SwitchToDefaultDBIfNeeded` | nenhum |
| `PathToFrontDCM` | `onlyfilename` |
| `KillOsiriX` | nenhum |

- Um link que termina em `.xml` sem comando é tratado como manifesto WADO.
- `Retrieve` e `CMove` precisam do PACS cadastrado em Settings > Locations com o
  mesmo nome que o link usa em `serverName`/`server`.

## Janelas (window level)

- Presets nativos na preferência `WLWW3`: dicionário nome → `[nível, largura]`.
- De fábrica: `CT - Brain` (50/100), `CT - Bone`, `CT - Pulmonary`, `CT - Abdomen`...
- Teclas 1 a 9 aplicam os presets (preferência de hot keys); `~` volta ao padrão.

## Protocolos de exibição nativos

- Preferência `HANGINGPROTOCOLS`: dicionário modalidade → lista de protocolos.
  O primeiro da lista é o padrão da modalidade. Os demais valem quando o campo
  `Study Description` do protocolo aparece na descrição do estudo (sem diferenciar
  maiúsculas). Código: `Horos/Sources/WindowLayoutManager.swift`.
- Campos (`Horos/Sources/ViewerOpener.swift`):

| Campo | Sentido |
| --- | --- |
| `Study Description` | texto procurado na descrição do estudo |
| `WindowsTiling` | grade de janelas: valor = (linhas − 1) × 4 + (colunas − 1); 1000 = todas |
| `ImageTiling` | grade de imagens dentro de cada janela |
| `SeriesOrder` | termos separados por vírgula; para cada termo, a **última** série cujo nome o contém; depois as demais |
| `SeriesOrderIgnoreCase` | ignora maiúsculas nos termos |
| `NumberOfComparativeToDisplay` | quantos exames anteriores abrir |
| `NumberOfSeriesPerComparative` | séries de cada anterior (mínimo 1) |
| `PreviousStudySameModality` / `PreviousStudySameDescription` | filtro dos anteriores |
| `Sync` | sincroniza a rolagem por posição |
| `Propagate` | propaga ajustes entre janelas |
| `WL` / `WW` | janela inicial (0/0 = padrão; 1/1 = faixa completa) |
| `RepeatSeriesIfNotEnoughSeries` | repete séries para preencher a grade |

- Exemplo de fábrica (mamografia): `WindowsTiling = 5` (2 × 2),
  `SeriesOrder = "R CC,L CC,R MLO,L MLO"`, `NumberOfSeriesPerComparative = 4`.
- Auto-organização de janelas: preferência `AUTOTILING`.

## API de plugins v1 (`IsiXPluginKit`)

Interface exata em
`plugin/SDK/IsiXPluginKit.framework/Versions/A/Modules/IsiXPluginKit.swiftmodule/arm64-apple-macos.swiftinterface`.
Compilada com Swift 6.4.2. Resumo do que importa para a neuro:

- Comandos de menu: `context.register(IsiXCommand(id:title:placement:requirement:))`.
  Locais: `.imageFilters`, `.roiTools`, `.database`, `.other`. Sem atalho de teclado.
- Visualizador (`IsiXViewer`): `series()`, `image()`, `geometry()`, `attributes()`,
  `windowLevel()`, `setWindowLevel(_:)`, `rois()`, `addROI(_:)`, `updateROI(_:_:)`,
  `removeROI(_:)`, `statistics(of:)`, `setCurrentSlice(_:)`, `addOverlay(_:)`.
- ROIs que se pode criar: ponto, linha, retângulo, oval, polígono, polilinha,
  pincel (máscara) e ângulo de três pontos. Texto e ângulo de Cobb só se leem.
- Banco (`IsiXDatabase`): `studies(matching:)`, `series(inStudy:)`,
  `images(inSeries:)`, **`openViewer(forSeries:)`**, `importFiles(at:)`,
  `writeDerivedSeries(_:)`.
- Eventos: `viewerOpened`, `viewerWillClose`, `sliceChanged`, `roiChanged`, `imagesAdded`.
- Entrada: `interceptInput` (clique, arrasto e teclas sobre a imagem).
- Rede: `find` (C-FIND) e `send`; **não há buscar/retirar (C-MOVE)** na API,
  mas o link `horos://?methodName=retrieve...` faz isso.
- Não há como fechar janelas nem definir a grade pela API; os comandos
  XML-RPC `CloseAllWindows` e `Close2DViewerWith...` existem.

## Compilação do plugin

- macOS 15+, Xcode 16+. `plugin/script/build.sh --configuration Release`.
- O projeto Xcode usa pasta sincronizada: todo arquivo `.swift` dentro de
  `plugin/NeuroLaudo/` entra no alvo sem editar o projeto.
- Assinatura ad hoc por padrão; a versão do IsiX publicada no GitHub desliga a
  validação de bibliotecas para aceitar plugins de terceiros.
- `script/run-isolated.sh` só funciona com o aplicativo de desenvolvimento
  (identificador terminado em `.local-development`), que é compilado do código-fonte.

## O link do botão do PACS do usuário

Formato (o identificador do exame e o nome do servidor não ficam no repositório):

    osirix://?methodName=Retrieve&retrieveOnlyIfNeeded=yes&ServerName=XXX
        &filterKey=StudyInstanceUID&filterValue=XXX&then=Open

O que o IsiX faz com cada parte (`Horos/Sources/XMLRPCInterface+Retrieve.swift`,
`Horos/Sources/HorosSchemeURL.swift`, `Horos/Sources/RISRequestServers.swift`).
A coluna da direita vale a partir da 6.0.4, feita pelo autor depois do pedido
[ThalesMMS/IsiX-DICOM-Viewer-macOS#48](https://github.com/ThalesMMS/IsiX-DICOM-Viewer-macOS/issues/48)
(lido no código da 6.0.6, commit `c6a718f`, e no README do IsiX):

| Parte | 6.0.3 | 6.0.4 em diante |
| --- | --- | --- |
| `methodName=Retrieve` | aceito | aceito; o nome `methodName` é escrito exatamente assim |
| Aspas em volta dos valores | removidas | removidas |
| `ServerName` / `serverName` | só `serverName`; `ServerName` dava "server name is empty" | os nomes dos parâmetros valem em qualquer caixa |
| Nome do servidor | igual à descrição em Locations | a descrição em Locations ou o AE Title do servidor, exatos ou sem diferença de caixa |
| `filterKey=StudyInstanceUID` | aceito (até nove filtros) | aceito; o nome do atributo tem de estar escrito certo, senão o pedido não é enviado |
| `retrieveOnlyIfNeeded=yes` | ignorado: buscava de novo | não busca o exame que já está completo no Mac (compara com o número de imagens que o servidor informa; se o servidor não informa, busca) |
| `then=Open` | ignorado: o exame chegava e não abria | abre o exame assim que chega a primeira série (confere a cada meio segundo, espera até 30 s, ajustável em `XMLRPCRetrieveOpenWaitSeconds`); `then=select` só seleciona na lista |
| `retrieveMode` | aceito (opcional) | aceito (opcional) |

A busca é DICOM (C-FIND e depois C-MOVE ou C-GET): o servidor precisa estar em
Settings > Locations, e o AE Title do IsiX é o destino do C-MOVE.

Desde a 6.0.4, quem abre o exame do link é o próprio IsiX. A abertura automática
do complemento (`plugin/NeuroLaudo/Sources/Glue/AutoOpen.swift`) espera 3 s depois
do fim do recebimento e não abre nada se o exame já estiver aberto; continua
valendo para exames que chegam sem link.

Desde a 6.0.5 o IsiX também declara o esquema `isix://`. Ao abrir, se os links
estão ligados e outro programa (o OsiriX MD, por exemplo) abre os links
`osirix://`, ele mostra um painel "Another application opens the links of IsiX
DICOM Viewer", com os botões **Make IsiX the Default** e **Not Now** e as opções
**Always at startup** e **Don't ask again** (`Horos/Sources/LinkSchemeStartupCheck.swift`).
Em Settings > Listener escolhe-se quais dos três esquemas o IsiX abre.

Na 6.2.2, visto em um Mac limpo e em português (01/01/2027), com um programa de mentira no lugar do OsiriX MD:

- **Ajustes… > Receptor DICOM > Abrir links com o IsiX…** abre uma lista com os três esquemas e o programa que abre cada um. Marcar
  `osirix://` passa o botão do PACS ao IsiX na hora; desmarcar o devolve ao OsiriX MD, também quando o IsiX o tomou pelo aviso da abertura.
- O IsiX devolve o esquema ao programa de quem o tomou (preferência `LinkSchemePreviousHandlers`). Se não sabe de quem foi, desmarcar não
  muda nada (lido em `Horos/Sources/LinkSchemeRegistry.swift`); para isso há `mac/botao-pacs.sh osirix`.
- A janela **Receptor DICOM** tem a altura da tela e abre mais abaixo: o fim dela, onde ficam os links, sai da tela até ser arrastada.
- Com o IsiX fechado, o clique no botão do PACS o abre, busca o exame e o mostra.
- O IsiX vem com um servidor de exemplo em Locais (AE Title ISIX, 127.0.0.1, porta 4444); `mac/conferir-pacs.sh` o deixa de fora.

## Porta de comandos (XML-RPC)

Desde a 6.0.7 (20/11/2026), links e porta de comandos são coisas separadas, cada
uma com sua opção em Settings > Listener, as duas desligadas de fábrica
(`Modules/IsiXPreferences/Sources/NetworkPreferences.swift`, README do IsiX):

- **Open [ isix:// , horos:// , osirix:// ] links** (`LinkSchemeSupport`): os
  links chegam ao IsiX como evento do próprio Mac e rodam dentro dele; nenhuma
  porta de rede é aberta. Vale na hora. Com os links desligados, o primeiro
  link faz o IsiX perguntar "Should I activate it now?" (botão **Activate**).
- **Activate the HTTP XML-RPC Server on port** (`httpXMLRPCServer`, porta 8080):
  a porta de comandos para outros computadores. O botão do PACS não precisa
  dela. Ligada, atende **só este Mac** até se escolher outra coisa
  (`httpXMLRPCServerAccessScope` registrado como `0`).
- Instalações antigas em que a opção única de antes estava marcada ficam com as
  duas ligadas e com o alcance que tinham (`LinkSupportMigration`).
- Para o teste automático, o IsiX é aberto com `-LinkSchemeSupport YES
  -httpXMLRPCServer NO`.

Até a 6.0.6, uma só opção, **Activate the URL support and HTTP XML-RPC Server on
port**, ligava os links e a porta; de fábrica a porta atendia qualquer endereço,
sem senha (registro de uma instalação nova da 6.0.3: "answering this Mac and any
address, WITHOUT a password"). A porta publica `dbwindowfind` (o banco, com nomes
e identificadores de pacientes), `DownloadURL`, `Retrieve` e `KillOsiriX`. O
aviso sobre isso foi enviado ao autor por e-mail em 20/11/2026, e a 6.0.7 adotou
as duas sugestões: separar os links da porta e fazer a porta atender só o
próprio Mac de fábrica.

## Conferido no servidor Mac do GitHub (15/11/2026)

Imagem `xcode-27-arm64`, macOS 27.0.1, Xcode 27.2, IsiX 6.0.3 notarizado.
Fluxo em `.github/workflows/isix.yml`.

- O complemento compila (arm64 e x86_64) e passa em `verify_bundle.py` ("loadable").
- `mac/instalar.sh` baixa e instala o complemento.
- `mac/botao-pacs.sh` roda sem erro e deixa o IsiX como destino de `osirix://`
  (sem OsiriX MD na máquina para disputar).
- O IsiX carrega o complemento: "Registering IsiX plugin app.neurolaudo.isixplugin
  0.1.0 (API 1)" e, do complemento, "NeuroLaudo 0.1.0 ativado, 14 comandos".
- Os 14 comandos aparecem no menu Plugins: seis janelas em Image Filters; quatro
  medidas em ROI Tools; três em Database; a ajuda em Others.
- Ao importar o fantoma, o complemento registra "exame recebido aberto: 1 série(s)".
- Na primeira abertura, o macOS pergunta se o IsiX pode encontrar dispositivos
  na rede local. Sem permitir, ele não alcança o PACS.
- Ao abrir uma pasta pelo Finder, o IsiX pergunta "Copy Files" ou "Copy Links".

- A abertura automática abre de fato um visualizador 2D com a série do fantoma
  ("Axial 2.5mm"), conferido por captura de tela.
- O atalho ⌃⌥4 do complemento aplica a janela de osso: o visualizador passa de
  "WL: 40 WW: 80" para "WL: 600 WW: 2800" e o registro mostra "janela aplicada: Osso".

Particularidade do servidor: as janelas do IsiX existem, mas só aparecem na tela
depois do comando de menu Window > Tile 2D Viewer Windows (o aplicativo é aberto
em segundo plano). Os testes desse dia usavam `hideListenerError`, o "modo servidor", que saiu deles em 29/12/2026. As capturas
ficam na versão `teste-isix` do repositório.

Conferido em 16/11/2026, no mesmo servidor:

- **Medidas.** O autoteste do complemento (`Glue/SelfTest.swift`, comando que só
  existe com `-NeuroLaudoAutoteste YES`) desenhou as marcas pelo kit e leu de
  volta: 5 de 5 conferências passaram.
  - Linha de 120 mm: NeuroLaudo 120,00 mm e a medida do próprio IsiX 120,00 mm.
  - Índice de Evans 0,35; desvio da linha média 6,0 mm para a esquerda, com as
    marcas rotuladas; ABC/2 (medida trocada em 24/12/2026) 6,00 mL (intervalo entre cortes de 2,50 mm lido da
    série); janela 600/2800 aplicada e lida de volta.
- **Protocolo de RM.** Ao chegar o exame de teste de RM, o complemento abriu as
  seis séries na ordem FLAIR, difusão, ADC, SWI, T1 e T1 pós-contraste; captura
  de tela com as seis janelas lado a lado.
- **Comparação com exame anterior.** Com um exame anterior do mesmo paciente no
  banco, o comando abriu a série equivalente (de oito para nove janelas).

Ainda não exercitado dentro do IsiX (em 16/11/2026 de manhã): o painel do
ASPECTS, as medidas com linhas desenhadas à mão e exames reais, cujos nomes de
série podem diferir dos do exame de teste. O aviso com botão Copiar foi visto
à tarde, no teste da volumetria (abaixo).

Conferido em 16/11/2026 (tarde), no mesmo servidor, com o exame de teste de T1
volumétrico (`make_phantom.py --t1`):

- **Volumetria, caminho do complemento.** O comando *Volumetria cerebral
  (pesquisa)…* copiou os 96 cortes da série aberta para um arquivo de volume,
  chamou o motor em Python como processo à parte, e o motor leu do arquivo a
  mesma orientação que o complemento tinha calculado ("PIR"). Registro:
  "volumetria: série copiada, 96 cortes, orientação PIR" e, seis segundos
  depois, "volumetria: concluída".
- **Séries gravadas pelo kit.** `writeDerivedSeries` seguido de `importFiles`
  pôs no exame duas séries novas: "NeuroLaudo: volumetria (pesquisa)", com 2
  imagens, e "NeuroLaudo: mapa da segmentação (pesquisa)", com 96 imagens na
  mesma posição dos cortes do T1 (o visualizador mostra as mesmas coordenadas
  nas duas janelas). O IsiX copia paciente e exame da série de origem.
- **Aviso com o resumo.** A tela com a frase para o laudo e os botões Fechar e
  Copiar apareceu como esperado (captura `6-volumetria-resumo.png`).
- Neste teste só a segmentação era de mentira (rótulos por limiar); o restante
  do motor era o de verdade. A segmentação de verdade é testada à parte
  (`docs/VOLUMETRIA.md`).

Fatos do kit usados na volumetria (lidos da interface e do `SDK/README.md`):
`viewer.image(slice:)` devolve os pixels em ponto flutuante, linha por linha, e
a geometria de cada corte; o centro do pixel (coluna c, linha r) fica em
`imagePosition + rowDirection·(c·columnSpacing) + columnDirection·(r·rowSpacing)`;
`startTask` roda o trabalho fora da linha principal; gravar e importar séries
exige a capacidade `database.import` no `Info.plist`.

- **Posição da série nova.** Ao abrir o mapa colorido, o IsiX o posiciona no mesmo corte (mesma
  posição em milímetros) em que o T1 está, e os dois visualizadores mostram as mesmas coordenadas.
  A numeração dos cortes do mapa sai no sentido contrário ao do T1 (o IsiX ordena a série nova a
  seu modo), o que não atrapalha a correspondência por posição. Captura: `docs/volumetria-no-isix.png`.

## Botão do PACS simulado, IsiX 6.0.6 (20/11/2026)

No servidor Mac do GitHub, com um PACS de teste (`engine/scripts/fake_pacs.py`)
guardando um exame de RM do fantoma que o IsiX não tinha. O IsiX foi aberto com
o servidor cadastrado (descrição "PACS de teste", AE Title `PACSFALSO`) e com o
receptor DICOM ligado (AE Title `ISIXTESTE`, porta 11113). O link foi aberto no
formato do PACS do hospital, com `ServerName` maiúsculo, valores entre aspas e o
nome do servidor igual ao AE Title (não à descrição):

    osirix://?methodName='Retrieve'&retrieveOnlyIfNeeded='yes'&ServerName='PACSFALSO'
        &filterKey='StudyInstanceUID'&filterValue='<exame de teste>'&then=Open

- **Primeiro clique.** O IsiX consultou o PACS (C-FIND do exame, das 6 séries e
  das imagens) e pediu o exame por C-MOVE; as 96 imagens chegaram ao receptor. O
  IsiX abriu o exame sozinho: uma janela com a primeira série (AX FLAIR) e as 6
  séries na coluna da esquerda (`docs/botao-pacs-simulado.png`).
- **Complemento.** Registrou "exame recebido já estava aberto (pelo IsiX); nada
  aberto pelo complemento": não houve janelas a mais.
- **Segundo clique** no mesmo link. O IsiX consultou o PACS uma vez e não pediu o
  exame de novo ("XMLRPC Retrieve: every study found is whole here; nothing is
  retrieved"); o exame voltou a ser mostrado.

Também nesta rodada: ao importar o relatório e o mapa da volumetria no exame, a
abertura automática viu o exame já aberto e não abriu nada (antes da mudança,
abriria de novo o protocolo daquele exame).

Não conferido: o PACS do hospital (aparelho, rede, AE Titles reais) e o OsiriX MD
disputando o botão no mesmo Mac.

## Linhas em duas vistas (25/12/2026)

- **Duas janelas (axial e coronal).** Conferido no IsiX 6.1.8 do servidor Mac, com o fantoma: o comando do menu
  leu as três linhas (2,8 x 2,0 x 2,4 cm, 7,0 mL).
- **Janela 3D MPR.** Conferido no mesmo servidor, com linhas desenhadas com o mouse em dois planos: o comando leu as
  três. O acesso (`mprWindows()`, permissão `viewer.mpr`) só existe do IsiX 6.1.8 em diante; por isso o complemento
  exige essa versão e o instalador a confere. O IsiX não deixa mudar o nome das linhas do MPR. O 2D Orthogonal MPR
  usa o mesmo acesso, mas não foi testado.
- **Janela dividida em quadros.** Lido no código: os quadros são sempre da mesma série, e o IsiX só informa o corte
  do quadro selecionado. O comando procura em todos os cortes. Não testado no IsiX.
- **Kit.** `plugin/SDK` é o da versão 6.2.2 (01/01/2027). O complemento passou a pedir o IsiX 6.1.9 (`database.series`, abaixo).

## O nome das séries e as séries partidas (31/12/2026 e 01/01/2027, IsiX 6.2.2)

Visto no servidor Mac com exames públicos reais (Imaging Data Commons) e lido no código do IsiX.

- **Nome.** O que o kit chama de nome da série (`seriesDescription`) é o nome do **protocolo** do aparelho (campo 0018,1030), e
  não o da série (0008,103E), que o IsiX mostra na lista em outro lugar. Em um exame GE real, as 15 séries chegam como
  "BRAIN WO/W". Nenhum exame sintético tinha nome de protocolo, e por isso os testes não mostravam isso; agora o `rm-nomes` tem, e
  uma série de dois ecos. O complemento lê o nome no cabeçalho do primeiro arquivo (`Glue/HeaderReader.swift`), e só usa o do kit se o arquivo não tiver nome.
- **Séries partidas.** O banco guarda uma série do DICOM em mais de um registro, todos com o mesmo identificador, quando ela
  tem ecos diferentes (T2* de dois ecos, T2 com densidade de prótons), fases do coração, ou um localizador no meio dos cortes.
  O mesmo exame recebido duas vezes, com o nome do paciente corrigido, também fica com cada série duas vezes.
- **Abrir.** Do 6.1.9 em diante, `openViewer(forSeries:)` com o identificador recusa uma série partida; é preciso a chave da parte
  (`databaseKey`, permissão `database.series`). O complemento escolhe a parte que se lê (`Glue/SeriesParts.swift`): não o
  localizador, o eco mais longo, a que tem mais imagens, a última que chegou. As outras continuam nas miniaturas do IsiX.
- **Recusa sem erro.** `openViewer` pode devolver nada, sem erro (falta de memória, arquivo com defeito): o complemento diz qual
  série não abriu.
- **Imagem de referência da GE.** As reformatações da GE, de RM e de TC ("COR CSP", "AX RECON"), começam por uma imagem de
  referência em outro plano. O IsiX só separa o localizador pelo nome e pelo tipo da imagem (código: `DICOMImportRules.isLocalizer`),
  e essa imagem fica dentro da série: a primeira não diz o plano da série, nem é um nível. Aqui: `SlicePlanes.stack`, e quem olha o
  plano olha o meio da série. O `rm-nomes` anterior tem uma em cada série axial.

## O IsiX em uso contínuo (28 e 29/12/2026, IsiX 6.2.2 em português)

Visto em um servidor Mac com o IsiX aberto por horas, nove exames sintéticos (`engine/scripts/make_worklist.py`) e dois
anteriores, com mouse e teclado; o que vem do código está marcado.

**Abrir**

- O IsiX abre um exame só pela primeira série, e em TC ela costuma ser o localizador. As séries sagitais abrem no último
  índice ("Im: 1/112"), em um corte só de ar.
- Um exame aberto antes volta com as janelas que tinha (`automaticWorkspaceLoad` e `automaticWorkspaceSave`, ligados de
  fábrica). O complemento não mexe em exame que abre com mais de uma janela.
- Dois cliques na lista deixam o paciente anterior na tela. O link `isix://?methodName=DisplayStudy&AccessionNumber=…` e o
  `Retrieve` com `then=Open` fecham **todas** as janelas antes de abrir, também as do mesmo paciente (código:
  `XMLRPCInterface+Opening.swift`, opção `closeAllWindowsBeforeXMLRPCOpen`); "Estudos recentes" também. O complemento guarda
  o que saiu da tela e, se o exame do link é anterior ao que se lia, põe os dois lado a lado (`Glue/ScreenMemory.swift`).
- Também pelo link, o IsiX abre a série da **miniatura selecionada** na lista, se as miniaturas que estão nela são do exame pedido
  (`ViewerOpener`, `thumbnailsStand`). Quando um exame fecha, fica selecionada a miniatura de uma das séries que estavam na tela: reaberto
  logo depois, ele começava por ela, e o complemento tomava isso por escolha do usuário. Agora ele só respeita essa série se houve um clique
  em uma miniatura, ou na linha de uma série da lista, depois que o exame fechou (`seriesClickedAt`, em `UI/AppKitDesk.swift`).
- Ao fechar tudo, o IsiX esconde as janelas antes de avisar que vão fechar: nessa hora já não há "janela da frente", e uma
  janela que está fechando não responde mais em que corte está. O complemento anota os dois enquanto se lê.
- `openViewer(forSeries:)` do kit abre só a série pedida: não restaura janelas guardadas nem fecha as que estão abertas.
- Cada lote que chega pela rede é dado como completo pelo kit. Quem sabe se a transferência acabou é o próprio IsiX
  (código: `RetrieveViewing.swift`; é o que ele escreve sobre a imagem, "Recebendo: 20 of 96 instâncias"): a classe
  `HorosRetrieveViewing` responde a fase e o total prometido, e o aviso `HorosRetrieveViewingStateDidChange` sai a cada
  mudança. O complemento os usa e, sem eles, espera 10 s sem imagem nova.
- O IsiX pode abrir o exame antes de avisar o complemento de que as imagens estão chegando. A janela aberta com a série
  incompleta é recarregada por ele enquanto o resto chega.
- Ao abrir uma série, o IsiX olha as teclas do último evento: Option pede um intervalo de cortes, Control abre em 4D, Shift
  junta séries (código: `ViewerSeriesLoader.swift`). As teclas de um atalho com ⌃⌥ ainda estão apertadas nessa hora; o
  complemento passa ao IsiX um evento neutro antes de abrir (`AppKitDesk.releaseKeys`).

**Janelas**

- A cada série que abre ou fecha, o IsiX arruma todas de novo, pela posição em que as encontra: a mesma sequência cai em
  um lugar diferente a cada exame. Fechar uma janela arruma de novo 0,3 s depois.
- Cada arrumação é uma animação que segura o IsiX por até 0,4 s, em qualquer Mac: um exame de sete séries perdia cerca de
  3 s só nisso. O complemento abre as séries sem essa arrumação, arruma uma vez no fim e desliga a animação enquanto está
  ativo, sem gravar nada nas preferências (`Glue/QuickWindows.swift`). No servidor, a RM de encéfalo passou de 9 s para 3 s.
- Cada janela que abre ou fecha refaz as listas de miniaturas de todas as outras: com dois exames na tela, abrir cada série
  leva cerca do triplo do tempo.
- Mudar o tamanho da janela multiplica o zoom, às vezes só ao desenhar; `requestOpeningScaleToFit` refaz o enquadramento
  de abertura. O zoom de séries travadas passa para as outras do mesmo plano.
- O primeiro clique em uma janela inativa só a ativa: a linha desenhada direto na outra janela se perde.
- Dois cliques na imagem ligam a tela cheia, e nela "Fechar todos os visualizadores" não age.
- **Visualizador 2D > Área da tela** (código: `TilingArea.swift`, preferência `TilingArea`) diz em que parte de cada monitor o
  IsiX põe as imagens, em frações da área visível; a barra de ferramentas e a coluna das miniaturas acompanham. Serve para
  deixar o Laudite ao lado das imagens. O complemento usa o mesmo ajuste (classe `HorosTilingArea`) para as imagens ficarem ao
  lado do painel fixo, e devolve a escolha do usuário quando o painel sai ou o IsiX é encerrado (`Core/PanelRoom.swift`).

**Mais de um monitor** (código da 6.2.2 e servidor Mac com uma, duas ou três telas virtuais a mais, 01/01/2027)

- De fábrica, o monitor da lista de exames fica sem imagens: com dois monitores, elas vão para o outro; com três, para os outros
  dois. **Ajustes… > Janelas e telas** diz, para cada monitor, se ele recebe os visualizadores 2D, e em qual fica a lista
  (preferências `NonViewerScreenIdentities`, `NonViewerScreens`, `DatabaseScreen` e `ReserveScreenForDB`, lidas ao abrir).
- Com imagens em mais de um monitor, um exame abre com uma série por monitor, e "lado a lado" reparte as janelas entre eles, da
  esquerda para a direita. Cada janela que abre reparte todas de novo: a do exame anterior empurrava séries de um monitor para o outro.
- Cada janela de imagem tem a sua barra de ferramentas, e cada monitor mostra a da janela da frente dele. O macOS avisa com 1 a 2 s
  de atraso que o monitor ativo mudou; aí o AppKit dá a vez à barra que está na frente naquele monitor, e ela a passa à imagem dela. A
  série ativa mudava sozinha depois de abrir o exame e depois do U. O complemento devolve a vez, a não ser que o usuário tenha
  clicado ou usado ⌘ nesse meio-tempo (`Core/LeadWindow.swift`).
- Ao fechar a janela de uma série, o IsiX marca uma arrumação para 0,3 s depois (`scheduleTiling`), e o comando `tileWindows:` não a
  cancela. Ela traz todas as séries para a frente, também de um MPR aberto: o complemento devolve a vez a ele (`isStray`, `keepTurn`).
- No MPR, a cruz é arrastada pelo centro (visto com a ferramenta de janela); `snapshot().cross` diz onde ela está. Com o MPR na frente,
  `frontmostViewer()` é a série que estava ativa quando ele abriu.
- Com outro programa na frente (o Laudite), o IsiX não tem janela ativa e, ao arrumar, dá a vez à última janela que pôs no lugar
  (`ViewerWindowArranger.tile`): a tecla ⌃⌥ seguinte valia para outra série, também com um monitor só. O complemento devolve a vez
  (`AppKitDesk.keepTurn`).
- Ainda com outro programa na frente, o macOS marca como ativa a janela que o IsiX ativa depois de um comando, mas não tira a marca da
  que era antes: duas séries podiam ficar marcadas. Ao clicar na mais antiga, o macOS a dava por ativa e não fazia nada, e as teclas
  continuavam valendo para a outra. Visto com o **U** em uma série e, com o laudo em tela cheia, em outra; com um só exame no arranjo de
  fábrica não aconteceu. O complemento tira as marcas velhas a cada clique e quando o IsiX volta para a frente
  (`AppKitDesk.clearOldTurns`).
- Ao vir para a frente (um clique em uma imagem, um exame que chega por link), o IsiX traz todas as janelas dele
  (`ApplicationLifecycle.willBecomeActive`, com `.activateAllWindows`): com a lista em um monitor e as imagens no outro, a lista cobria o
  laudo inteiro. O clique chega antes do aviso do macOS, e o aviso vem duas vezes, a segunda meio segundo depois, já com a lista na frente. O
  complemento anota a ordem das janelas no primeiro aviso e, nos monitores em que o usuário não clicou, põe as do IsiX de volta embaixo das
  que as cobriam: `order(.below, relativeTo:)` aceita a janela de outro programa (`Core/ReportScreen.swift`, `UI/AppKitDesk.swift`). A cada
  aviso repetido, que com o IsiX ocupado pode vir segundos depois, faz isso de novo. Medido no Mac Intel virtual, bem mais lento que um Mac de
  verdade: o laudo fica coberto uns 50 a 100 milésimos de segundo por clique, e até meio segundo no primeiro clique depois de abrir um exame.
- Com o laudo em tela cheia e sem imagens abertas, o IsiX não tem nenhuma janela à mostra: ao trazê-lo para a frente, o macOS troca a tela
  cheia pela mesa em que está a lista (ajuste "Ao alternar para um aplicativo, alternar para um Espaço com janelas abertas", ligado de fábrica).
  Enquanto o IsiX está atrás de outro programa, o complemento deixa uma janela invisível, de um ponto, no monitor das imagens, e o macOS não
  troca mais. Quando é o usuário que chama o IsiX (⌘Tab ou Dock), o complemento traz a lista: o macOS não diz por que o programa veio para a
  frente, e quem diz são o último clique, a última tecla e o Dock, que só está na lista de janelas (camada 20) quando está à mostra
  (`HiddenList`, em `Core/ReportScreen.swift`; `castAnchor` e `weighAnchor`, em `UI/AppKitDesk.swift`).
- O IsiX só guarda o lugar da lista ao ser encerrado (`DBWindowFrame`). Encerrado à força depois de ela ter sido levada para o segundo
  monitor pela primeira vez, ele a abre no principal e passa a tê-lo como o escolhido. Encerrado normalmente, ela volta para onde estava.
- O botão **Banco de dados** da barra das imagens fecha as imagens e mostra a lista (`databaseWindow:`); com ⇧, só mostra a lista. Ao fechar a
  última imagem com ⌘W, a lista passa a ser a janela ativa, e o complemento a põe à vista (`AppKitDesk.becameKey`).
- O macOS guarda a posição de um painel (`setFrameAutosaveName`), mas, quando o IsiX é aberto de novo, leva para o monitor principal, na mesma
  proporção, o que estava no segundo: as escalas voltavam para cima do laudo. O complemento guarda os lugares dele em `NeuroLaudoLugares`, um
  para cada conjunto de monitores (`Core/PanelPlace.swift`, `UI/PanelKeeper.swift`).
- **Ocultar a janela do banco de dados enquanto houver visualizadores 2D abertos**, na mesma tela de ajustes (`HidesDatabaseWindowWhileReading`),
  vem desligada. Ligada, a lista some com a primeira imagem e volta quando a última fecha.
- Os servidores do GitHub só têm uma tela; `mac/teste/tela.m` cria as outras com as classes de tela virtual do próprio macOS.

**Séries e exames**

- As séries do mesmo exame rolam juntas pela posição, desde que os cortes na tela difiram em menos de 0,1 radiano, uns 6 graus
  (`PARALLELPLANETOLERANCE-Sync`, que nenhuma janela mostra e é lida a cada corte; nas sincronizadas à mão, 0,78). Em uma lombar
  com o axial em blocos, um por disco, o T1 parava quando o T2 passava ao disco seguinte: com o complemento ativo valem 0,78,
  só na memória (`Glue/TiltedSlices.swift`). O corte escolhido é o mais próximo do centro do outro, de preferência paralelo a
  ele, e a até duas espessuras de distância.
- Entre exames, a trava ("Sincronizar séries (estudos diferentes)")
  guarda a diferença do momento em que é ligada, e vale nos dois sentidos. Fica em cada imagem (`DCMView`): `syncSeriesIndex` (−1:
  solta) e `syncRelativeDiff`, a posição dela menos a da imagem da janela da frente. A posição é a do canto da imagem no eixo
  principal: com o axial em blocos de inclinações diferentes nos dois exames, a diferença certa muda de um bloco para o outro. O
  complemento a corrige a cada corte (`keepTogether` em `UI/AppKitDesk.swift`), e para de mexer se o usuário solta a trava.
- `sliceChanged` chega dentro da troca de corte, antes de o IsiX avisar as outras janelas: o que se muda ali já vale para elas.
- Ao trocar a série de uma janela, o IsiX escolhe o corte pela posição guardada no banco, que só serve para cortes paralelos: em
  uma lombar com o axial em blocos, do T2 no corte 14 ia ao T1 no 12, em outro disco. A ordem dos avisos: o corte atual duas vezes, o
  primeiro corte, o primeiro de uma janela que o kit diz não existir, o corte escolhido já com a série nova, e só uns 0,3 s depois
  `viewerOpened`. Sem corte paralelo à vista, a série começa do primeiro corte, e as sincronizadas com ela vão junto.
  `Glue/PlaceKeeper.swift` guarda o plano em que cada janela estava e leva a série nova a ele.
- Abrir uma série com Option apertado faz o IsiX perguntar o intervalo de imagens ("De", "Até"): o complemento solta as teclas do
  atalho antes de abrir ou trocar qualquer série.
- ⌘→ e ⌘← trocam a série de todas as janelas de uma vez e misturam os dois exames; com o par da tecla U na tela, o
  complemento assume essas teclas.
- A linha desenhada fica no banco do IsiX com o nome, mesmo depois de fechar o programa: em uma série do próprio exame,
  "OsiriX ROI SR" (número 5002, modalidade SR), gravada quando a janela fecha ou troca de série (código:
  `ViewerROIAutosave.swift`). Essa gravação sai como `imagesAdded`, com o AE Title do próprio IsiX: para o complemento, parecia
  um exame chegando, e o que acabara de ser fechado voltava para a tela 10 s depois. Aberta como imagem e levada ao MPR,
  essa série abre a pergunta "Uncertain slice order", que trava o IsiX até alguém responder.
- Option com a roda do mouse engrossa o corte no modo escolhido em "Slab espesso" (MIP de fábrica) e o liga sozinho; ao
  contrário, afina e desliga. Visto na série fina da angio-TC: 1,6, 6,4 e 12,8 mm. O programa que imita o mouse precisa
  apertar a tecla Option de verdade: marcar só o evento da roda não basta.
- Na lista de exames, Enter abre o exame da linha. Quando a última janela de imagem fecha, o IsiX deixa o foco na miniatura
  da última série, e ali Enter abre de novo o mesmo exame: ao concluir, o complemento devolve o foco à lista
  (`selectDatabaseOutline`).
- A lista é uma `NSOutlineView` em `BrowserController.currentBrowser.databaseOutline`; cada linha de exame responde
  `studyInstanceUID`. É por ela que o complemento acha e marca o próximo por laudar, na ordem e com o filtro que estão na tela.
  Quando exames novos entram acima, a linha marcada continua a do mesmo exame.
- A roda do mouse passa os cortes da imagem sob o ponteiro com o teclado em outro programa (visto com o TextEdit na frente).
- O tempo de abrir é quase todo o de montar uma barra de ferramentas por janela, não o de ler as imagens: no Mac Intel virtual,
  a RM de 772 imagens de 512 x 512 levou o mesmo que a de 128 x 128. Memória do IsiX: 425 MB vazio, 1,2 GB com essa RM, 1,7 GB
  com uma angio-TC de 598 cortes e a anterior. Medido em 01/01/2027 no M1 virtual: 0,8 s por janela, e mais da metade é o painel da barra
  (`ToolbarPanelController`) que cada janela cria. 4, 9, 14 ou 17 botões, sem o do NeuroLaudo ou com a barra dentro da janela
  (`USEALWAYSTOOLBARPANEL2 NO`) dão 6 a 6,7 s para 7 janelas.
- O mesmo em tela Retina (1512 x 982, a única do M1 virtual), 7 janelas: 10 a 13 s; com a barra escondida (**Janela > Mostrar barra de
  ferramentas do viewer 2D**), 8,5 a 11 s. Para onde vai esse tempo (`sudo sample`, IsiX 6.2.2): 38 % no painel da barra, quase todo em
  `NSWindow.setToolbar`; outros 38 % em refazer a lista e o menu de séries (`SeriesListPresenter.build`). O IsiX os refaz em **todas** as
  janelas do exame cada vez que uma passa a ser a principal (`windowDidBecomeMain`, `activeWindowChanged`), e `openViewer(forSeries:)` torna
  principal a que abriu: com 7 séries, são dezenas de vezes. Mais da metade disso é perguntar ao macOS, a cada série do menu, se as janelas
  estão na mesa visível (`severalViewersAreOnScreen`, `isOnActiveSpace`). O kit só abre uma série por vez e não há preferência que evite
  isso: só o autor do IsiX pode mudar.
- **Tela Retina** (01/01/2027): o desenho e o `scaleValue` são em pixels da tela, e não em pontos: o mesmo zoom em uma Retina dá metade do
  tamanho. Na série o kit diz quanto vale um ponto (`pointSize`); no MPR, não (`addOverlay` só entrega o plano e o desenho), e
  `NSApp.mainWindow` é nula com outro programa na frente: vale a escala da janela de MPR (`AppKitDesk.reconstructionScale`).
- Com outro programa na frente, as janelas que o complemento abre ficam atrás dele, e o teclado continua com ele. A faixa de
  miniaturas só aparece quando o IsiX vem para a frente. O menu principal do IsiX 6.2.2 não usa ⌃⌥ com nenhuma tecla.
- Na primeira abertura o IsiX pergunta se deve procurar atualizações, e a pergunta desliga todos os menus até ser respondida. Nos
  testes ela é evitada com `-CheckHorosUpdates NO`; o "modo servidor" também a escondia. Uma tecla só chega ao complemento
  quando chegou à própria imagem (`takesViewerInput`): o que se digita em uma pergunta do IsiX nunca vira comando.
- **Modo servidor** (Ajustes… > Receptor DICOM; preferência `hideListenerError`): não mostra erros de rede e esconde a lista ao
  abrir. Não usar nos testes: a lista some e o IsiX se comporta diferente do Mac do usuário.

**Busca automática (Rede > Janela de consulta/recuperação automática…)**

- Consulta os servidores de tempos em tempos e traz o que achou, com até três exames anteriores de cada paciente. O cadeado
  pede a senha de administrador do Mac. Até 20 exames por vez, e espera enquanto mais de cinco estão chegando.
- Guardada em `savedAutoDICOMQuerySettingsArray` (uma consulta por item: `DICOMNodes` com "endereço:porta", `DICOMNodesAETitle`,
  `dateFilterMatrix`, `modalityStrings`, `autoRefreshQueryResults` em minutos, ou em segundos se negativo, `autoRetrieving`,
  `NumberOfPreviousStudyToRetrieve`, `retrieveSameModality`). Continua com a janela fechada. Ao abrir o IsiX, só recomeça quando
  a janela é aberta uma vez, ou sempre, com `restartAutoQueryAndRetrieve` ligada: **Ajustes… > Locais > Reiniciar as
  configurações de consulta e recuperação automática do DICOM, na inicialização**.
- O aviso de que um link falhou (servidor não encontrado, consulta recusada, nenhuma imagem em 30 segundos) só aparece com
  `httpXMLRPCServerShowFailureAlerts` ligada, que vem desligada: **Ajustes… > Receptor DICOM > Mostrar um alerta quando uma
  ordem XML-RPC ou URL falhar**. Sem ela, o botão do PACS que falha não mostra nada.
- O exame anterior chega por último: era ele que o complemento abria sozinho com a tela vazia. Com essa busca ligada, o
  complemento não abre nada do que chega (`AutomaticFetch` em `Glue/AutoOpen.swift`). O link do botão do PACS continua abrindo o exame
  pedido, e o complemento o arruma (teste em Linux; não visto no Mac com as duas coisas ligadas).

**Complemento**

- `.viewerOpened` do kit chega quando a série termina de carregar, e também quando uma miniatura troca a série da janela.
- Um erro lançado por um comando abre um alerta que trava o IsiX: o complemento trata todos.
- Uma tecla pode chegar duas vezes ao complemento se uma janela fecha enquanto ela é tratada.
- `interceptInput([.keyDown])` só vale sobre a imagem 2D e antes das teclas do IsiX; as do menu (⌘→) não passam por ele.
- O kit não fecha, move nem amplia janelas; isso é feito com os comandos de menu do próprio IsiX (`UI/AppKitDesk.swift`).
- Os menus em português: **Plug-ins** > **Filtros de imagem**, **Ferramentas de ROI**, **Banco de dados**, **Outros**.
- Se a permissão de rede local do macOS for negada na primeira abertura, o IsiX não alcança o PACS. Fica em Ajustes >
  Privacidade e Segurança > Rede Local.
- O estado do exame na lista (0 vazio, 1 não lido, 2 revisado, 3 ditado, 4 validado) muda com `database.updateStudy`, que pede
  a capacidade `database.write`; a coluna **Estado** mostra a mudança na hora.
- Rede no kit: `context.network()` lista os servidores (`nodes()`, com `acceptsQuery`) e busca exames (`find`, nível de
  exame, série ou lista de trabalho; pede a capacidade `network.query` no `Info.plist`). Não traz exames: para isso, o link
  `Retrieve` **sem** `then=Open`, que não fecha janela nenhuma. O IsiX executa os links fora da linha principal, um por vez,
  ignora o mesmo link repetido dentro de 1 s e não pede confirmação para `Retrieve`.
- A busca de séries (`IsiXNetworkQuery(level: .series, studyInstanceUID: …)`) responde número, data, modalidade, nome e
  quantidade de imagens de cada série, sem a parte do corpo. É por ela que o complemento sabe o nível da coluna quando o nome
  do exame é o da tabela TUSS ("RM - Coluna cervical ou dorsal ou lombar").
- O IsiX tem uma busca própria de exames comparativos, o "PACS On-Demand" (preferência
  `searchForComparativeStudiesOnDICOMNodes`, desligada de fábrica; servidores em `comparativeSearchDICOMNodes`): lista os
  exames do paciente que estão no PACS no painel de histórico e na coluna de miniaturas. O kit não a alcança.

- `sliceLocation` no banco do kit é a coordenada do primeiro pixel no eixo dominante da normal (no axial, o z do canto), e 0 quando
  nenhum eixo domina: com blocos inclinados, não é a altura do corte.
- `close()` do kit fecha uma janela de imagem sem perguntar nada; com o arranjo automático ligado, as que ficam se rearrumam.
- O kit não lê pixels de série fechada: para isso o complemento lê o arquivo (`Core/PlacedSlice.swift`: sem compressão, em JPEG sem
  perda, `Core/LosslessJPEG.swift`, ou em JPEG 2000, `Core/JPEG2000.swift`). Quem lê JPEG 2000 é o macOS (ImageIO), direto dos dados do
  DICOM, sem o cabeçalho de arquivo JP2. Com 12, 13 ou 16 bits, com ou sem sinal, ele devolve 8 bits: os de cima, arredondados, do menor
  valor possível para o maior (visto no macOS 26).
- O IsiX guarda os arquivos como chegam (`ListenerCompressionSettings` 0) e, ao buscar, pede sem compressão
  (`preferredSyntaxForIncoming` 2, `AETransferSyntax` "+xi"); o PACS pode mandar comprimido mesmo assim.

## O banco de dados: onde fica e o que a limpeza apaga (01/01/2027, IsiX 6.2.2 em português)

Visto em um Mac limpo do GitHub, com exames sintéticos, menos o que diz "lido no código".

- No primeiro uso, o IsiX pergunta onde guardar os exames: **Usar documentos** ou **Escolher a pasta…**. A pergunta não diz que
  Documentos pode estar no iCloud. Só nas aberturas seguintes, se existir a ligação
  `~/Library/Mobile Documents/com~apple~CloudDocs/Documents`, ele oferece passar o banco para uma pasta `.nosync` (lido no código,
  `ICloudDriveDetector.swift`; o servidor não tem iCloud para ver esse aviso). Com uma pasta criada na hora (⇧⌘H, **Nova Pasta**), o
  banco fica nela, também depois de fechar e abrir o IsiX, e Documentos continua vazio.
- Limpeza automática, de fábrica: só por espaço livre, abaixo de 1 GB, a partir do exame adicionado há mais tempo, e nunca um com
  comentário, laudo, marca, máscara ou imagem-chave. Ficam sempre os bloqueados, os de um álbum, os abertos e os das últimas duas
  horas (na regra por data, sete dias); até 50 por vez, antes de gravar cada lote que chega e a cada 15 minutos (lido no código,
  `AutoCleanupPolicy.swift`, e dito pelo próprio IsiX em **Visualizar limpeza automática…**).
  Conferido com a data de chegada recuada em dez dias: de quatro exames, saíram os três sem marcas e ficou o medido; com **Não
  excluir um estudo com comentários, laudo, ROIs ou imagens-chave** desligado, o medido também saiu; o do álbum **Casos
  interessantes** ficou. Os álbuns automáticos (**Hoje MR** e outros) são filtros: não recebem um exame arrastado.
- Regra por tempo (**Excluir estudos nestas condições**): julga os exames de um paciente juntos, pela data mais recente. Conferido na
  tela, com **Não aberto durante o último: Duas semanas**: sairiam a TC medida, aberta 16 dias antes, e a RM nunca aberta, chegada
  20 dias antes; ficariam o anterior de um paciente cujo exame atual foi aberto há três dias, o do álbum e o do dia. Quinze minutos
  depois de aberto, o IsiX apagou os dois primeiros, e só eles, e avisou ("Estudos excluídos: 2"). **A caixa principal só fica
  marcada se uma condição já estiver**: sem nenhuma, o IsiX a desmarca sem avisar.
- Um aviso do IsiX trava a tela até o **OK**. A limpeza avisa o que apagou (no máximo uma vez por hora), que o limite está perto
  ou que não achou o que apagar, e emenda um aviso no outro. Com ele na tela, o comando de arrumar as janelas não faz nada: as
  séries que o complemento abria ficavam uma sobre a outra (500 x 500, 12 pontos para o lado), também depois do **OK**. O IsiX
  guarda para depois da resposta o exame pedido por link (`XMLRPCInterface+Opening.swift`), e o complemento passou a fazer o
  mesmo (`AutoOpen.whenAnswered`), com um aviso dele que fica na tela até a resposta (`MeasureOutcome.stays`).

## Ferramentas de ângulo (29/12/2026, IsiX 6.2.2 em português)

Lido no código e visto no servidor Mac, com o mouse:

- **Ângulo** (tecla A): três cliques, vértice no segundo. No kit é `.angle`, com três pontos. A tecla vale também no MPR.
- **Ângulo de Cobb**: na seta ao lado das ferramentas, sem tecla de fábrica. Quatro cliques, dois por linha. No kit é `.other`, com
  quatro pontos: só o nome da marca ("Ângulo de Cobb 1"; "Cobb" em todas as línguas) diz qual é a ferramenta.
- O IsiX mostra o ângulo e o que falta para 360° (Ângulo) ou para 180° (Cobb). O complemento mede a abertura do V.
- **No MPR, um clique a menos de 10 pontos da linha de um eixo gira o eixo e não marca o ponto.** No ângulo caloso, é o clique do
  vértice, na linha média. Dois cliques no plano (sem ferramenta de desenho na mão) o ampliam sem os eixos; a barra de espaço
  esconde os da vista em que se clicou por último.
- O complemento não pode mudar o nome das marcas do MPR, mas cada uma tem um identificador fixo: ele guarda o nome que deu e não mede
  a mesma marca duas vezes. A janela de MPR não aparece no kit como "a da frente"; `AppKitDesk` olha a ordem das janelas.
- Com o painel fixo aberto, a barra de ferramentas encolhe e os botões mudam de lugar (atenção nos testes com o mouse).

## Marcas selecionadas (31/12/2026, lido no código do IsiX 6.2.2)

- Um clique só tira a seleção das marcas da própria vista. Cada janela, e cada plano do MPR, continua com a última linha desenhada
  ali selecionada. Por isso "selecionada" só vale como escolha de quem lê quando há duas na mesma imagem (Shift e clique).
- A lista de marcas de um corte vem da última desenhada para a primeira, e um clique muda a ordem.
- O primeiro clique em outra janela só a traz para a frente.

## MPR 3D (02/01/2027, IsiX 6.2.2 em português)

Lido no código e visto no servidor Mac:

- **Abrir:** `mprViewer:` da janela da série. Se o MPR dela já está aberto, só o traz para a frente; senão, abre outro na parte útil inteira
  do monitor da série (`visibleFrame`), e não na área das imagens. Com cortes irregulares o IsiX faz perguntas: o complemento só abre
  séries com corte até 2,5 mm, sem falha e com 3 cm ou mais (`SlicePlanes.volume`).
- **Pelo kit:** `snapshot()` diz os três planos e a cruz; `moveCross(to:)` a leva a um ponto do paciente; `align` gira os planos, menos com o
  mouse apertado naquela janela. Os eventos são `.opened`, `.planesChanged` e `.willClose`. Mover e girar pede a permissão
  `viewer.mpr.drive`. Zoom, rotação da imagem, o plano que enche a janela e o corte grosso não estão no kit: o complemento usa o gesto do
  trackpad, o duplo clique e as chaves `clippingRangeMode` e `clippingRangeThicknessInMm` da janela (`AppKitDesk.changePlanes`).
- **O MPR que perde a série:** se a janela de que ele saiu passa a mostrar outra (miniatura, ⌘→, tecla K), o IsiX solta o MPR (`detachSource`,
  `PreviousSeriesHold`): ele continua aberto e funcionando, mas sem dono. `viewer2D` fica vazio, o `snapshot()` do kit dá erro
  (`viewerClosed`), **Fechar este exame** não o fecha, e a mesma série reaberta ganha outro MPR. Ele ficava na tela depois do exame
  concluído. O complemento fecha os que as séries cobrem e, quando o exame sai da tela, todos os dele (`closeLostPlanes`); o exame vem das
  imagens do próprio MPR (`pixList`, `studyObj`). Com o MPR ortogonal 2D, o curvo ou o 3D abertos, o IsiX não troca a série da janela.
- **Gantry inclinado:** antes de qualquer visualizador 3D, o IsiX pergunta se corrige a inclinação (`displayWarningIfGantryTitled`), até a
  resposta virar regra (**Não perguntar novamente**, ou **Ajustes… > 3D > Inclinação do gantry**; `GantryTiltCorrectionPolicy`: 0 pergunta,
  1 corrige, 2 nunca). Com **Sim**, ele desloca os cortes na própria janela da série, e a geometria que o kit dá passa a ser a corrigida: o
  ponto do paciente não muda. Com **Não**, o MPR abre torto, e a cruz vai para outro lugar. Se depois a resposta é **Sim**, o IsiX traz de
  volta o MPR que já estava aberto, com a marca **Inclinação corrigida**, e ele continua torto. Por isso o complemento confere a série depois
  de abrir (`PairedPlanes.isTilted`), fecha o MPR torto e nunca reaproveita um aberto antes da correção (`closeUncorrected`). A pergunta sobre
  os valores muito altos da TC (metal) só aparece na renderização de volume, não no MPR.
- **O MPR recém-aberto é mostrado de novo:** `openObliqueMPR` chama `showWindow` outra vez na volta seguinte do programa. Fechado antes disso,
  ele reaparece vazio, sem comandos, e fica na tela até depois do exame: `closePlanes` espera essa volta.
- **Com o mouse:** arrastar uma linha longe do centro gira os outros dois planos, e não o plano em que ela está. Dois cliques em um plano o
  fazem encher a janela, e mais dois trazem os três de volta. A barra de espaço esconde as linhas.
- **Teclas:** o kit não entrega as do MPR; o complemento as ouve pelo AppKit. De fábrica, **Y** é a ferramenta da cruz do **MPR ortogonal
  2D** (`OrthoMPRCross`, valor 40 em `HOTKEYS`), que não faz nada sobre uma série nem no MPR 3D. No ortogonal, continua sendo dele.
- **O ponto embaixo do ponteiro:** o kit só o diz em um clique. Em uma tecla, o complemento pergunta à vista da imagem
  (`ConvertFromNSView2GL:`, menos meio pixel; o corte é `curImage`, que em uma janela dividida é o de cada quadro).
- **O primeiro clique** em uma janela que não é a ativa só a ativa (`FirstClickOnlyActivatesViewer`, ligado de fábrica). Desligado em
  **Ajustes… > Visualizadores > Mouse e interação**, ele já desenha com uma ferramenta de medida, também no MPR; para arrastar as linhas dos
  eixos, continua precisando do clique que ativa.

## Áreas, pontos e rótulos (30/12/2026, IsiX 6.2.2 em português)

Lido no código e visto no servidor Mac, com o mouse:

- **Teclas das ferramentas, de fábrica:** L comprimento, A ângulo, E oval, P ponto, C polígono fechado, O polígono aberto, D lápis,
  T texto, Q seta, S seletor, R repulsor, B pincel; W janela, M mover, Z zoom, I girar; Y a cruz do MPR ortogonal 2D; V e H espelham; 0 a 9 e ~ são
  as janelas.
- **A oval cresce do centro para fora:** o clique é o centro, e o arraste leva o canto.
- **A ordem das marcas muda.** `rois()` traz na frente a última desenhada **ou a última em que se clicou**; as criadas pelo kit
  (`addROI`) vão para o fim. O número do nome de fábrica ("Oval 1", "Oval 2") é o primeiro livre e diz qual veio antes.
- **O rótulo também é clicável.** Um clique em cima de uma marca ou do rótulo dela a seleciona e move; não desenha outra. O rótulo
  fica 8 pontos à direita e abaixo da marca e foge da própria marca, dos outros rótulos e da borda da janela. O do ponto tem quatro
  linhas; o da área, quatro; o da linha, duas.
- As marcas ficam guardadas com o exame ao fechar e voltam ao abrir. **ROI > Excluir todos os ROIs desta série** as apaga.
- `statistics(of:)` dá a mesma média que o rótulo mostra. No MPR não há estatística nem leitura dos pixels pelo kit.
- **Cliques:** `interceptInput([.mouseDown, …])` recebe o clique com o botão esquerdo antes do visualizador e, com `true`, fica com
  ele, mesmo em cima de uma linha dos eixos; no MPR, `interceptMPRInput`, que já traz o ponto em coordenadas do paciente. As teclas do
  MPR não chegam ao complemento pelo kit: é preciso ouvi-las pelo AppKit.
- **O primeiro clique em outra janela só a traz para a frente** (é o padrão do IsiX): não desenha nem chega ao complemento. As teclas já
  vão para a janela nova.
- No MPR, os eixos são desenhados por cima de `addOverlay`; `snapshot().cross` diz onde eles se cruzam, e um texto pode fugir deles.
- `addOverlay` desenha sobre a imagem e as marcas, abaixo do texto do visualizador, em coordenadas de pixel da imagem (o centro do
  primeiro é 0,0); `position` diz o corte, e `pointSize`, quanto vale um ponto da tela.
