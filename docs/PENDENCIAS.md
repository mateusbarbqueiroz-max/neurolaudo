# Pendências

Atualizado em 02/01/2027.

## Situação do Mac

O Mac atual do usuário é antigo demais para o IsiX (que exige macOS 15 ou mais
novo). O Mac novo chega por volta de **4 de janeiro de 2027**.

Até lá, o único Mac disponível é o servidor do GitHub. Nele o complemento já é
compilado, instalado e exercitado dentro do IsiX (`docs/FATOS-ISIX.md`, seção
"Conferido no servidor Mac").

Entre 24 e 27/12/2026 o usuário usou o IsiX e o NeuroLaudo em um Mac emprestado com chip Intel (primeira instalação
fora do servidor). O IsiX dele está em português.

## Do usuário

| Pendência | Quando | Importância |
| --- | --- | --- |
| **O IsiX não alcança o PACS do hospital** ("Não há rota…", tempo esgotado), embora o OsiriX do mesmo Mac busque. Rodar no Terminal o comando do "jeito rápido" (`docs/GUIA-INSTALACAO.md`, Passo 2) e colar o resultado **na conversa**, nunca no GitHub: ele compara os servidores do OsiriX e do IsiX e testa cada um; com a palavra `copiar`, iguala o IsiX ao OsiriX. Se os dois estiverem iguais, conferir em **Ajustes > Privacidade e Segurança > Rede Local** se o IsiX está permitido; se estiver, o caminho é a informática do hospital | Quando estiver num Mac com o OsiriX e a VPN | Alta: sem isso o botão do PACS não funciona |
| Testar o botão do PACS, seguindo `docs/GUIA-INSTALACAO.md`. Se o IsiX disser que o pedido não foi enviado, conferir no link se está escrito `StudyInstanceUID` (na transcrição de 15/11 veio `StudyInstancrUID`) | Depois do item acima | Alta |
| Responder ao Thales (pedido 48 do IsiX, fechado por ele): só depois do teste do botão. O rascunho em inglês está na conversa de 18/12/2026; nada foi publicado | Depois do item acima | Média |
| **Usar as teclas do dia a dia** em exames reais (`docs/atalhos.pdf`, uma folha para imprimir) e dizer o que atrapalha: o arranjo que se abre sozinho, as teclas 1 a 6 como janelas de TC, os avisos | Quando houver um Mac | Alta: eu só as usei com exames sintéticos e públicos, e nunca ao lado do Laudite |
| **Dizer o que mudar nas frases novas do laudo** (tabela abaixo), nas janelas de TC e nas páginas da volumetria: a lista seguiu por e-mail para revisão em 01/01/2027, numerada de 1 a 17 | Quando a resposta chegar; não precisa de Mac | Alta: elas vão para o laudo |
| Dizer se sente falta da ideia que ficou em `docs/ANALISE-PLANTAO.md`: um clique só na coluna, e o NeuroLaudo acha os outros discos. O método simples trocaria um nome em 5 de 108 pacientes, e por isso não entrou | Depois de usar a tecla R em exames reais | Baixa: poupa uns quatro cliques por exame |
| Responder às **escolhas** da lista abaixo, se alguma incomodar. Sem resposta, fica como está | Depois de usar em exames reais | Baixa |
| Perguntar à informática do hospital se o IsiX pode buscar sozinho os exames do dia (guia, "Exames do dia já no Mac") | Depois que o IsiX alcançar o PACS | Média: acaba com a espera de cada exame |
| Mandar ao Claude os nomes das séries do serviço: **Plug-ins > Banco de dados > Nomes das séries (para ensinar o NeuroLaudo)** já copia a lista; colar na conversa | Quando os primeiros exames tiverem passado pelo IsiX | Média: os nomes não reconhecidos são ensinados ao NeuroLaudo |
| Conferir os valores das janelas de TC (encéfalo 40/80, AVC 40/40, subdural 75/215, osso 600/2800, angio-TC 200/700, partes moles 50/350) | Quando puder | Média |
| Ver os exemplos da volumetria (`docs/exemplo-volumetria.png`, `docs/exemplo-conferencia.png`, `docs/volumetria-no-isix.png`, `docs/exemplo-comparacao.png`) e dizer o que mudar | Quando puder; não precisa de Mac | Média |
| Instalar o motor de volumetria (Passo 8 do guia) e rodar em um T1 volumétrico e, com o Passo 9, num FLAIR; conferir o mapa colorido e contar o tempo que levou | Quando houver o Mac novo (precisa de Apple Silicon) | Alta para a volumetria: é o primeiro teste em exame real |
| Se houver laudos do NeuroQuant de exames antigos, rodar a nossa volumetria nos mesmos exames e comparar | Depois do item acima | Média: mostra o quanto os dois métodos diferem |
| Em um paciente com dois exames com T1 3D, rodar a volumetria no exame antigo e depois no novo, e ver a página de comparação (Passo 8 do guia) | Depois dos dois itens acima | Média: é o primeiro teste da comparação em exame real |

### Frases novas, ainda não aprovadas

Escritas pelo Claude entre 28 e 30/12/2026 no estilo das máscaras. As de Evans, linha média, hematoma, ASPECTS, corpo caloso,
Scheltens, volumetria e lesões no FLAIR já tinham sido aprovadas; as do ângulo caloso e do Cobb, em 30/12/2026.

| Frase | DF Star | Sabin |
| --- | --- | --- |
| Lesão medida (com mais de uma, "Lesão 2") | Lesão: medindo 2,3 x 1,8 cm. | Lesão medindo 2,3 x 1,8 cm. |
| Comparação, no fim de qualquer medida feita nos dois exames | … No exame de 10/01/2026: 1,9 x 1,5 cm. | igual |
| Só a medida (fica copiada logo depois de medir) | 2,3 x 1,8 cm (1,9 x 1,5 cm em 10/01/2026) | igual |
| Estenose carotídea | Artéria carótida interna esquerda: estenose entre 50-69% na bifurcação carotídea pelo critério NASCET. | Estenose entre 50-69% na bifurcação carotídea esquerda pelo critério NASCET. |
| Suspeita de suboclusão | Artéria carótida interna esquerda: estenose acentuada na bifurcação carotídea, com menor luz de 1,0 mm e calibre distal de 3,0 mm, reduzido; porcentagem pelo critério NASCET não aplicável. | Artéria carótida interna esquerda com estenose acentuada na bifurcação carotídea, com … |
| Tonsilas cerebelares | Transição craniocervical: tonsilas cerebelares 7,0 mm abaixo da linha de McRae. | Tonsilas cerebelares 7,0 mm abaixo da linha de McRae. |
| Densidade de uma área (só fica copiada, para o meio da frase) | densidade média de 62 UH (35 UH no lado contralateral) | igual |
| ADC de uma área (só fica copiado) | ADC médio de 0,45 x 10-3 mm²/s (0,80 no lado contralateral; razão de 0,56) | igual |
| Outra sequência ou mapa de perfusão (só fica copiada) | razão de 1,84 em relação ao lado contralateral | igual |
| Fazekas | Substância branca: focos hiperintensos em T2/FLAIR (Fazekas periventricular 1 e profunda 2). | Focos hiperintensos em T2/FLAIR na substância branca dos hemisférios cerebrais (Fazekas periventricular 1 e profunda 2). |
| Fazekas 0 | Substância branca: sem alterações de sinal significativas (Fazekas 0). | Substância branca dos hemisférios cerebrais sem alterações de sinal significativas (Fazekas 0). |
| Atrofia global | Redução volumétrica encefálica: leve (GCA 1). | Redução volumétrica encefálica leve (GCA 1). Com nota 0: Volume encefálico preservado (GCA 0). |
| Koedam | Lobos parietais: atrofia posterior (escala de Koedam 1 à direita e 2 à esquerda). | Atrofia parietal posterior (escala de Koedam 1 à direita e 2 à esquerda). |
| Técnica, RM | Aquisição em aparelho de ressonância de 3,0 T, sem injeção intravenosa de meio de contraste paramagnético. | Técnica: Sequências multiplanares ponderadas em T1, T2, FLAIR, difusão e SWI. |
| Técnica, TC | Aquisição volumétrica em tomógrafo multidetectores, sem injeção intravenosa de meio de contraste iodado não-iônico. | Técnica: Aquisição volumétrica em equipamento de múltiplos detectores, com reconstruções multiplanares. Contraste: Não utilizado. |
| Exame anterior no Mac | Ressonância magnética do encéfalo do dia 10/01/2026. | Exame comparativo: Ressonância magnética do encéfalo de 10/01/2026. |
| Sem exame anterior no Mac | Imagens DICOM de exames anteriores indisponíveis. | Exame comparativo: Não disponível. |

O contraste e o campo magnético vêm do cabeçalho das imagens e dos nomes; sem o campo, fica "___ T" para preencher. Quando o nome do
exame e as séries se contradizem, a lacuna fica no contraste ("…, ___ injeção intravenosa de meio de contraste…"; no Sabin,
"Contraste: ___."), e um aviso na tela diz por quê.

Duas frases já aprovadas ganharam uma ressalva em casos especiais (01/01/2027): no ASPECTS, sem o lado escolhido, sai "___" no lugar do
lado; na volumetria, abaixo de 20 anos a frase traz só os volumes ("sem comparação com a faixa etária, a referência começa aos 20
anos"), e acima de 86 diz "percentis extrapolados acima de 86 anos".

### Escolhas que só quem usa pode fazer

| Situação | Como está hoje |
| --- | --- |
| **N P** e **N X** pulam, sem dizer, um exame ainda não laudado quando o mesmo paciente tem outro 12 horas ou mais depois dele | o antigo continua na lista, mas não é oferecido |
| **N X** com um exame antigo aberto sozinho na tela, sem **U** | conclui o exame antigo, como qualquer outro |
| **K** com o exame anterior ao lado | arruma o de hoje e deixa aberta a janela do anterior |
| Duas coleções no mesmo exame | o texto fala em um hematoma de cada vez, sem numerar |
| Linha média desviada, com o lado não reconhecido | a frase sai sem o lado (poderia sair "___") |
| Vértebra de transição (**N R**) | **↑** e **↓** trocam o nível; não há o nome "L6" |

## Do Claude

| Pendência | Depende de |
| --- | --- |
| Com a lista do comando Nomes das séries: ensinar ao NeuroLaudo os nomes "não reconhecidos" | a lista colada pelo usuário |
| Conferir com o PACS do hospital que U acha e traz o exame anterior (com o PACS de teste, funciona) | o IsiX alcançar o PACS |
| Volumetria em exame real: ajustar o que o primeiro teste no Mac mostrar (tempo, memória, nomes de série) | teste do usuário no Mac novo |
| Volumetria: ver se as notas automáticas de qualidade cabem na memória do Mac novo e, se couberem, oferecê-las como conferência extra | Mac novo |
| Volumetria: ajustar a página de comparação com o exame anterior (palavras, estruturas, limites) | opinião do usuário e primeiro uso em exame real |
| Volumetria: no banco público de 101 adultos, a medida se repetiu cerca de duas vezes pior que nos 20 voluntários que dão o limite em uso, em todas as idades, e a causa não foi achada. Saber de que lado fica o aparelho da clínica: dois T1 3D do mesmo voluntário, em dias diferentes | o usuário, se um dia puder |
| Lesões no FLAIR: ajustar o que o primeiro uso em exame real mostrar (tempo, memória, qualidade do mapa) | teste do usuário no Mac novo |
| Tecla U na coluna em exame real: ver no registro (arquivo do Passo 3 do guia) se o PACS do hospital manda as imagens em JPEG-LS ("sagitais sem leitura"). Nesse caso o nível sai sempre "aproximado", e vale a pena ensinar o NeuroLaudo a lê-las (sem compressão, em JPEG sem perda e em JPEG 2000 ele já lê) | o primeiro uso no Mac novo |
| Ler o teste completo de segunda-feira, 4 de janeiro, a primeira rodada automática depois da versão de 01/01. Ela é no macOS 27, onde ainda não foi visto se o JPEG 2000 é lido como no 26 ("U na coluna lê os sagitais também em JPEG 2000") | a rodada automática |
| Apagar no GitHub os ramos `mesa` e `mesa-codigo` e a versão `mesa` (saídas dos testes, só exames sintéticos). Não atrapalham: `mesa.yml` os reaproveita | uma sessão com permissão para apagar |

## Feito

- **Tecla U na coluna** (01/01/2027): o nível do exame anterior sai também quando o PACS manda as imagens em JPEG 2000, e o ruído do ar
  em volta do paciente deixou de atrapalhar a conta (45 dos 78 pares reais com nível certo; eram 44). Conferido no IsiX com um exame de
  teste em JPEG 2000. Falta ver com exames do hospital.
- **Exames neste Mac: fora do iCloud e sem encher o disco** (01/01/2027). Ensaiado em um Mac limpo do GitHub, com o IsiX em português.
  No primeiro uso, o guia manda escolher uma pasta fora de Documentos, que o iCloud pode levar para a nuvem. A limpeza automática do
  IsiX nunca apagava um exame medido; quatro opções resolvem (Passo 7, "Para o disco não encher"). Falta ver em um Mac com iCloud.
- **Exame que chega com um aviso do IsiX na tela** (01/01/2027): as séries ficavam empilhadas em um canto, também depois do **OK**, e uma
  tecla ⌃⌥ apertada no Laudite não fazia nada nem dizia por quê. Agora o exame espera o **OK** e abre arrumado. Até lá, o NeuroLaudo
  escreve embaixo na tela que há um aviso do IsiX e que o exame espera. Uma etapa nova do teste automático (`avisos`) confere isso.
- **Ensaio do primeiro dia no Mac novo** (01/01/2027): em um Mac do GitHub com chip da Apple, sem IsiX nem NeuroLaudo, segui o guia do
  começo ao fim, com os comandos como estão escritos. Funcionaram a instalação do IsiX, do NeuroLaudo e da volumetria (2 minutos, 2,5 GB),
  o botão do PACS (de teste) com o IsiX aberto e fechado, e passar o botão do OsiriX para o IsiX e de volta, agora pela tela do próprio
  IsiX. O `conferir-pacs.sh` deixou de contar o servidor de exemplo que vem com o IsiX. O instalador passou a dizer de qual versão para
  qual atualizou, e a versão é a data. No lugar do OsiriX MD havia um programa de mentira: falta ver com o verdadeiro.
- **Tela Retina** (01/01/2027), como a do MacBook: conferida com uma tela virtual. Corrigidos os nomes dos discos no MPR, que encolhiam com
  o Laudite na frente, e o tamanho das imagens do **U** quando cada exame fica em uma tela de tipo diferente.
- **Mais de um monitor** (01/01/2027), nunca visto antes porque os servidores só têm uma tela. Conferido com telas virtuais, dois e três
  monitores, exames sintéticos e o IsiX 6.2.2 em português. Corrigido: o exame que abria com uma série por monitor e não era arrumado, o
  **U** que empurrava séries de um monitor para o outro, a série ativa que mudava sozinha e o **N Z** que trazia série já fechada. A mudança
  da série ativa acontecia também com um monitor só, com o Laudite na frente (`docs/ANALISE-PLANTAO.md`). Falta ver nos monitores do usuário.
- **O laudo em um monitor e as imagens no outro** (02/01/2027), o arranjo de fábrica, depois que o usuário disse que lauda com dois monitores.
  Corrigido: a lista de exames que cobria o laudo a cada exame e a cada clique em uma imagem; os avisos e painéis que saíam por cima dele; e os
  painéis arrastados para o segundo monitor, que voltavam para o do laudo ao reabrir o IsiX. Com imagens nos dois monitores, o clique em uma
  imagem só muda o monitor em que foi dado, o **U** não põe mais os dois exames embaixo do laudo, e um clique em uma série sempre a deixa
  ativa, também depois de teclas ⌃⌥ com o laudo na frente. Conferido em telas virtuais, com um editor de texto no lugar do Laudite, em
  janela e em tela cheia, com a lista em um ou no outro monitor e com o das imagens em pé. Falta ver nos monitores do usuário, com o
  Laudite de verdade.
- **Exame reaberto e U sem a mesma sequência** (02/01/2027): um exame aberto de novo logo depois de concluído começava por outra série, e as
  teclas valiam para ela. E **U** em uma série que o anterior não tem só dizia que não havia equivalente: agora entra a mais parecida do
  mesmo plano, e o aviso diz o que faltou. Conferido no IsiX.
- **MPR dos dois exames lado a lado** (02/01/2027): no crânio, com cortes finos nos dois, **U** no MPR abre o do anterior no mesmo ponto, na
  mesma inclinação e no mesmo tamanho, e o que se faz em um o outro acompanha. O encaixe das duas cabeças foi medido em 99 pares de RM e 4 de
  TC de crânio de pacientes reais do acervo público: nenhum errado passou; na dúvida, entram as séries, e o aviso diz. Nos outros casos, **U**
  compara as séries no ponto da cruz. **U** de novo devolve o MPR. Conferido no IsiX com exames sintéticos, com um e com dois monitores.
- **MPR do anterior com outra sequência** (02/01/2027): se o anterior só tem o T1 3D sem contraste, ou feito em outro plano, é ele que entra, e o
  aviso diz qual dos dois tem contraste. Na TC, serve a série fina com qualquer filtro. Medido em 75 pares reais de T1 com e sem contraste: 42
  lado a lado, todos certos; nos outros, a dúvida fica dita e entram as séries.
- **Encaixe de duas TC de crânio** (02/01/2027): em aparelhos que preenchem com −2048 o que fica fora do círculo da imagem, o encaixe podia
  passar com 5 mm de erro. Corrigido e medido de novo em 6 pares reais: 5 certos (até 2,8 mm no pior ponto) e 1 recusado, por dúvida.
- **Tecla Y** (02/01/2027): MPR com a cruz no ponto em que está o ponteiro. De uma série de cortes grossos, abre o do T1 3D do exame. **Y** de novo
  volta às séries, no ponto da cruz; com a comparação na tela, abre os MPR dos dois exames. As letras do NeuroLaudo passaram a valer também
  dentro do MPR, sem **⌃⌥**, e ele fica ao lado do painel fixo. Conferido no IsiX, com o laudo na frente e sem ele, com as imagens em um e nos
  dois monitores. Falta ver com exames do hospital e no Mac do usuário.
- **MPR na TC de crânio** (02/01/2027): conferido no IsiX com exames sintéticos: **Y** sobre o corte de 5 mm abre o MPR da série de 1 mm em
  partes moles, e **U** põe o do controle ao lado. Com o gantry inclinado, o IsiX pergunta se corrige a inclinação: com **Sim**, tudo fica no
  lugar; com **Não**, os planos saem distorcidos, e o NeuroLaudo fecha o MPR e avisa. Antes, ele dizia que faltavam cortes finos. Falta ver
  com TC reais.
- **MPR que sobrava na tela** (02/01/2027): com o MPR aberto, se a janela da série passava a mostrar outra (miniatura, **⌘→**, **K**), o IsiX
  deixava o MPR sem dono: ele não fechava mais, nem com o exame concluído, e o paciente seguinte abria com o MPR do anterior ainda na tela.
  Agora o NeuroLaudo o fecha quando as outras séries o cobrem e sempre que o exame sai da tela. Conferido no IsiX.
- **Volumetria a partir de 60 anos** (02/01/2027): medida em 101 voluntários públicos de 21 a 79 anos, a repetição do hipocampo, do córtex,
  da substância branca e do encéfalo piora com a idade. O limite da página de comparação ficou 1,3 vez maior nessa faixa
  (`docs/VOLUMETRIA.md`). Em 1,5 T só havia 10 pessoas, e nada mudou.
- **Versão publicada em 01/01/2027**: 698 testes do complemento e 80 do motor em Linux e, dentro do IsiX 6.2.2, o teste completo com
  77 de 77 conferências (servidor com chip da Apple, macOS 26). O que mudou desde 30/12:
  - a revisão do programa inteiro e o uso com exames reais públicos, também dentro do IsiX: erros corrigidos, medidas e limites em
    `docs/ANALISE-PLANTAO.md`;
  - coluna: o T2 adquirido abre no lugar do 3D ou da reformatação dele, e todos os sagitais começam na linha média, mesmo quando o
    localizador está longe dela;
  - volumetria: criança e adolescente sem percentis, aviso acima de 86 anos, um resultado antigo estragado não impede a comparação dos
    outros, e a falta de espaço em disco é dita;
  - o que está nos itens de 01/01/2027 acima.
  Falta o uso com exames do hospital.
- **Conferência com exames reais de acervo público** (31/12/2026; Imaging Data Commons, anonimizados; nenhum entrou no repositório).
  Até aqui tudo tinha sido testado com exames sintéticos. Os números e os limites estão em `docs/ANALISE-PLANTAO.md`. O que mudou:
  - nomes: mais séries reconhecidas, e o exame de coluna em partes abre uma de cada vez (**K** passa para a outra);
  - tecla **U** na coluna: a versão de 30/12 podia pôr o exame anterior em outra vértebra na torácica (15 de 29 comparações
    reais). Agora o nível vem dos sagitais, com aviso quando há dúvida;
  - tecla **U** com séries finas (ouvidos, sela): podia ficar 1 a 2 cm fora e dizer "no mesmo nível". Agora a cabeça é procurada
    também no plano da imagem, e a dúvida é dita;
  - tecla **U** na TC de crânio com o gantry inclinado, ou com a cabeça mais fletida, em um dos exames: podia ficar até 27 mm fora.
    Agora a inclinação é procurada também, e o aviso a diz (medido em controles simulados de 17 TC reais);
  - técnica: podia dizer "sem contraste" em exame que teve. Agora lê também a via, o ingrediente e a dose, e os nomes de todas as
    séries; se o nome do exame contradiz, fica "___" com um aviso;
  - ADC: em um corte com muito fundo, o valor podia sair dez vezes maior. A unidade passou a ser a da série inteira;
  - lado contralateral: o apoio da cabeça da TC e o ruído do ADC enganavam a linha média, e a segunda área era ignorada. Agora vale
    o eixo de simetria da imagem.
  Falta o uso no IsiX com exames reais do hospital.
- **Versão publicada em 30/12/2026**, com tudo o que está abaixo: 466 testes do complemento em Linux e, dentro do IsiX 6.2.2 (Mac Intel
  do GitHub), o teste completo com 35 de 35 conferências. Na tela pequena do outro servidor (1024 x 768), os itens da coluna só serão
  vistos na rodada de segunda-feira, 4 de janeiro.
- Níveis da coluna pela tecla R (30/12/2026), a última das ideias da análise do plantão: um clique em cada disco do sagital, e cada
  corte axial do exame mostra no alto o nível em que está (disco ou vértebra). Vale no 2D e no MPR, com ↑ ↓ para trocar o nível
  (vértebra de transição). Se parece faltar um disco, um aviso diz onde, e os níveis que dependem dele saem com "?". Quem conta os
  discos é o médico: o programa só dá os nomes.
  Conferido em Linux e à mão no IsiX 6.2.2 em português, com o mouse e as teclas, em exames sintéticos de coluna lombar e cervical,
  no 2D, e de TC lombar, no MPR (30/12, Mac Intel do GitHub). Em uma lombar sintética com lordose e o axial em blocos, cada um no
  plano do seu disco (até 32 graus), o nível saiu certo nos 20 cortes, e também no axial do MPR girado no disco. Falta o uso em
  exame real.
- A série que entra em uma janela abre onde se estava naquele plano (30/12/2026). O IsiX escolhe o corte pela altura do canto da
  imagem, que não serve quando cada bloco do axial tem a sua inclinação: do T2 no corte 14 ia ao T1 no 12, em outro disco. Um axial
  aberto na janela de um sagital começava do primeiro corte e, desde que T1 e T2 rolam juntos entre os blocos, levava os outros axiais
  com ele. Agora vale, nesta ordem: o lugar da própria janela, o das outras janelas do exame, o último visto naquele plano. Só entre
  séries com o mesmo sistema de coordenadas; topograma, MIP que gira e localizador em três planos ficam de fora. Conferido em Linux e à
  mão no IsiX 6.2.2 (30/12, Mac Intel do GitHub), na lombar sintética com blocos inclinados: nos dez cortes testados a série nova abriu
  no mesmo corte (antes, oito iam para outro), do sagital ao axial e de volta, e com ⌘→ e ⌘←. O topograma só foi conferido em Linux.
  Custa até 8 milésimos de segundo por janela. Falta o uso em exame real.
- Exame anterior no mesmo disco também quando os blocos têm outra inclinação (tecla U, 30/12/2026). A posição em milímetros não
  basta: o que os dois exames têm em comum é o lugar do corte dentro do bloco do disco. **U** acerta por ele, e a cada corte o
  complemento ajusta a trava do IsiX, que guarda uma diferença só. Se você solta a trava, ele não mexe mais. Conferido no IsiX com
  dois exames sintéticos do mesmo paciente (30/12, Mac Intel do GitHub): nos 20 cortes, o par rolou 1 com 1 até 20 com 20; antes, sete
  ficavam um corte atrás. Também saiu a caixa "Intervalo / De / Até", que aparecia ao apertar ⌃⌥U depois de ⌘→ e não deixava a
  série voltar. Uma sagital do anterior aberta à mão, ao lado do exame arrumado, começa na linha média. Falta o uso em exame real.
- T1 e T2 axiais da coluna rolam juntos também de um disco para o outro (30/12/2026). O IsiX só faz uma série acompanhar a outra com
  menos de 6 graus de diferença entre os cortes: na lombar com o axial em blocos, um por disco, o T1 parava no disco anterior. Com o
  complemento ativo, o limite passa a 45 graus, o que o IsiX já usa nas séries sincronizadas à mão; nada fica gravado. Vale para
  qualquer exame: um FLAIR e um SWI com inclinações diferentes também passam a rolar juntos. Conferido no IsiX antes e depois da
  mudança, corte a corte e com salto de uma ponta à outra. Falta o uso em exame real.
- Tonsilas cerebelares e média de uma área pela tecla G (30/12/2026), a segunda e a terceira das ideias da análise do plantão:
  - tonsilas: a linha de McRae e um ponto na ponta da tonsila (ou uma segunda linha, em T), no sagital da série ou do MPR. A frase vai
    para o texto do exame; a referência (Aboulezz et al., 1985) só aparece na tela;
  - área: densidade na TC, ADC no mapa da difusão, com o lado contralateral. Só fica copiada. Cada marca ganha o nome do que é, porque
    o IsiX muda a ordem delas a cada clique e a comparação saía invertida. O outro lado é conferido pelo meio da cabeça, achado na
    imagem: uma área na linha média não é tomada por contralateral.
  Conferido em Linux (410 testes do complemento) e à mão no IsiX 6.2.2 em português, com o mouse, em exames sintéticos (30/12, Apple
  Silicon do GitHub): as médias foram as que o IsiX mostra, e as distâncias, as calculadas à mão. Falta o uso em exame real.
- Ângulo caloso e ângulo de Cobb pela tecla G (29/12/2026), a primeira das ideias que ficaram da análise do plantão:
  - G lê as ferramentas Ângulo (tecla A) e Ângulo de Cobb do IsiX, em qualquer janela do exame e no MPR; duas linhas nos
    platôs, em exame de coluna, também dão o Cobb. A frase vai para o texto do exame, no formato do DF Star ou do Sabin;
  - avisa quando falta um clique, quando o coronal está inclinado mais de 20° (ângulo caloso) e que a curvatura foi medida deitada;
  - G de novo sobre a mesma lesão completa a medida (o segundo eixo, a altura em outro plano) ou a troca, se foi apagada e
    refeita no mesmo lugar. Antes, virava "Lesão 2" e a frase antiga ficava no texto. Linhas medidas em separado e
    selecionadas juntas valem como uma medida só.
  Conferido em Linux (386 testes do complemento) e à mão no IsiX 6.2.2 em português, com o mouse, em exames sintéticos (29/12,
  Mac Intel e Apple Silicon do GitHub): no 2D e no MPR o valor foi o mesmo que o IsiX mostra, arredondado. No teste completo
  dentro do IsiX, com a versão publicada (29/12, Mac Intel do GitHub), 28 de 28 conferências. No MPR, os eixos
  prendem o clique do vértice: dois cliques no coronal o ampliam sem eles. Falta o uso em exame real.
- Plantão simulado e melhorias do dia a dia (28 e 29/12/2026), a pedido do usuário: o Claude usou o IsiX 6.2.2 em
  português no servidor Mac, com nove exames sintéticos de regiões diferentes e dois anteriores, como quem lauda 60 por
  dia, e mudou o que custava cliques ou tempo. O que saiu disso (uso em `docs/GUIA-INSTALACAO.md`, Passo 7, e
  `docs/ATALHOS.md`; o que se aprendeu do IsiX em `docs/FATOS-ISIX.md`):
  - uma letra para cada ação, direto sobre a imagem (N e a letra, ou ⌃⌥ e a letra) e um painel fixo com os mesmos botões;
  - o exame se arruma sozinho por região, com cada sequência sempre no mesmo lugar, e a arrumação do usuário fica guardada
    (N O); a RM de encéfalo de teste abre em 3 s, contra 9 s antes, porque as janelas não deslizam mais a cada série;
  - exame anterior ao lado com U, no mesmo corte, zoom e janela, também quando o botão do PACS o traz por cima do atual;
  - G reconhece a medida desenhada e, com os dois exames na tela, escreve o valor de hoje e o de antes;
  - técnica e exame anterior copiados com N T; escalas visuais e ASPECTS pelo teclado; NASCET;
  - N X conclui o exame (avisa de série não vista, copia, fecha, volta ao Laudite) e N Z traz de volta o último;
  - o exame concluído fica como "ditado" na coluna Estado da lista do IsiX, e a lista fica com o próximo por laudar
    marcado: Enter abre. Pula os ditados, os antigos de quem tem exame mais novo e os de mais de três dias antes;
  - exame que chega devagar do PACS se arruma quando a transferência termina, sem mexer nas janelas de quem já lê;
  - U traz do PACS o exame anterior que não está no Mac, e o aviso do exame diz que ele existe; uma opção do painel (desligada
    de fábrica) traz esse exame sozinha ao abrir o atual;
  - só serve de anterior um exame da mesma parte do corpo, feito em outro dia: antes, um tórax podia aparecer como anterior de
    um crânio, e a coluna cervical como anterior da lombar. Nos nomes da tabela TUSS que só listam opções ("RM - Coluna
    cervical ou dorsal ou lombar"), a parte do corpo vem do nome das séries, também no PACS;
  - concluir um exame deixa na tela, já arrumado, o outro exame que o paciente fez no mesmo dia;
  - a volumetria (ou as lesões) que termina com outro paciente na frente diz de quem é e não abre o mapa por cima dele;
  - os painéis das escalas e do ASPECTS fecham quando o exame deles sai da frente, e cada nota entra no texto na hora;
  - o painel fixo não cobre mais as imagens: elas ficam ao lado dele;
  - o mesmo número de paciente só vale com o mesmo nascimento ou nome (clínicas diferentes repetem números);
  - os botões do painel ficam sempre no mesmo lugar, acima das frases, que mudam de tamanho a cada exame;
  - o exame fechado com linhas desenhadas não volta mais sozinho para a tela (o IsiX grava as linhas ao fechar, e o
    complemento tomava isso por um exame chegando); o mesmo para a volumetria que termina depois de o exame ser concluído;
  - as teclas ⌃⌥ podem valer com o cursor no Laudite, sem clicar na imagem (opção do painel, desligada de fábrica);
  - N P abre o próximo por laudar da lista;
  - com a busca automática do IsiX ligada, os exames que chegam ficam na lista, e nenhum se abre sozinho.
  Conferido em Linux (346 testes do complemento), no teste completo dentro do IsiX 6.2.2 (29/12, Mac Intel do GitHub, versão
  publicada: 26 de 26 conferências) e à mão. Em 15 exames seguidos só pelo teclado,
  cada um abriu arrumado em 2 a 4,5 s, o anterior entrou ao lado em 1 a 2 s e concluir levou menos de 1 s, sem janela
  esquecida nem memória crescendo (Apple Silicon, exames pequenos). Exames de tamanho real em um Mac Intel virtual, bem mais
  lento: `docs/ANALISE-PLANTAO.md`. ASPECTS com os dois exames na tela: a nota vai para o exame atual, como o painel diz.
  Com todos os servidores fora do ar, nada trava nem abre janela de erro. Com a busca automática ligada, o botão do PACS abre e
  arruma o exame, clicado antes ou depois de a busca trazê-lo. Com um editor na frente no lugar do Laudite, um exame atrás do
  outro foi aberto, comparado e concluído só com ⌃⌥ e a letra, sem o editor perder o cursor. Falta o uso em exame real, o PACS do hospital,
  exames grandes em Apple Silicon e ligar a busca automática pela janela dela (pede a senha do Mac).

- Lesões no FLAIR (22 e 23/12/2026), a pedido do usuário: comando **Lesões no FLAIR (pesquisa)…** com relatório,
  mapa das lesões em vermelho sobre o FLAIR, frase nos formatos DF Star e Sabin e comparação com o exame anterior.
  Conferida contra marcação manual em 110 exames públicos de teste: a rede sozinha marcava demais; com um sinal
  mínimo de 1,3 vez a substância branca normal, o erro mediano caiu de 9,4 para 2,8 mL (`docs/LESOES-FLAIR.md`).
  Saudáveis e repetição medidos de novo com o sinal mínimo. Conferido no servidor
  Mac em 23/12: motor de verdade (0,6 mL, igual ao Linux, em 9 min) e o comando dentro do IsiX 6.1.8, com a rede de mentira.

- Escala de Scheltens (MTA) (19/12/2026), para a máscara de RM de encéfalo do Sabin: o radiologista escolhe
  a nota de cada lado e a frase vai para o texto para o laudo, antes da volumetria. Conferido em Linux
  (97 testes) e dentro do IsiX no servidor Mac: o teste escolhe 3 à direita e 2 à esquerda na janela, e a
  frase sai certa nos formatos DF Star e Sabin. Frases aprovadas pelo usuário. Falta o uso num exame de verdade.

- Teste que o Thales pediu, no servidor Mac (18/12/2026, IsiX 6.1.8): links ligados à parte, porta de comandos
  (XML-RPC) desligada, link no formato do hospital apontando para um PACS de teste. O IsiX buscou o exame
  (96 imagens), abriu sozinho e, no segundo clique, não buscou de novo. Não apareceu a pergunta "Should I
  activate it now?". Falta o PACS do hospital, no Mac novo.

- Índice do corpo caloso (18/12/2026), para a máscara estruturada de EM: quatro linhas no corte sagital médio;
  a frase entra no texto para o laudo ("Índice do corpo caloso (1): 0,40." no Sabin). Conferido em Linux
  (95 testes) e dentro do IsiX no servidor Mac: o autoteste desenha as quatro linhas, confere 0,40 e a frase
  no texto do Sabin (autoteste 7 de 7). Falta só o uso à mão num exame de verdade, com o Mac novo.
- Texto para o laudo no formato das máscaras (18/12/2026): máscaras do Sabin (9 arquivos) e do DF Star (copiadas
  do Web RIS) recebidas, sem dados de paciente; os textos das máscaras não ficam no repositório, que é público.
  Comando **Clínica do texto para o laudo: Sabin ou DF Star** (DF Star sem escolha); linha média, hematoma, ASPECTS,
  Evans e a frase dos hipocampos da volumetria nos dois formatos. Conferido em Linux (93 testes do complemento,
  44 do motor) e dentro do IsiX no servidor Mac, com o fantoma: o texto sai no formato do DF Star e, depois da
  troca, no do Sabin, com o ASPECTS e a volumetria já feitos. Linha média, hematoma e Evans à mão: só em Linux.
- Revisão do código do complemento (04/12/2026): 7 correções. Painel do ASPECTS: mostra para que
  exame vai a pontuação e não a guarda se a janela da frente for de outro exame ou se não houver exame
  identificado. Medida sem exame identificado avisa que não entrou no texto para o laudo; o texto para o
  laudo, com uma série sem exame na frente, mostra o último exame medido, com aviso. Mensagem do
  espaçamento entre cortes com os números certos; série grande demais recusada com mensagem, em vez de
  derrubar o IsiX; abertura automática sem abrir uma série a mais quando uma série do protocolo falha.
  Conferido em Linux (91 testes) e no servidor Mac: compila e, dentro do IsiX, com o fantoma, o painel
  mostra para que exame vai a pontuação e marcar M2 leva "ASPECTS 9" ao texto para o laudo
  (`docs/exemplo-aspects.png`). O painel ficou mais largo (o texto da coluna da direita encostava na
  borda). Não conferido num Mac: o caso de dois exames abertos (fica para o usuário, na tabela acima).
- Texto para o laudo (22/11/2026): comando em **Plugins > ROI Tools** que junta as frases das medidas
  (linha média, hematoma, ASPECTS, Evans) e da volumetria do exame aberto, uma por linha, para colar no
  Laudite. Copiar leva só as frases; avisos ficam fora. Só na memória, nada gravado. Frases provisórias,
  até chegarem as máscaras. Conferido dentro do IsiX no servidor Mac, com o fantoma: depois da volumetria,
  a janela mostra a frase e o exame, e Copiar a põe na área de transferência (`docs/exemplo-texto-laudo.png`).
- Estudo das lesões no FLAIR (21/11/2026, `docs/LESOES-FLAIR.md`): a versão por fatias roda em cerca de
  6 GB e dá o mesmo resultado do WMH-SynthSeg original, conferido num exame inteiro (mesmo rótulo em
  100 % dos voxels). Repetição medida em 164 exames públicos. Não faz parte do complemento.
- Volumetria comparada com o exame anterior do mesmo paciente (21/11/2026): página nova no relatório,
  com a variação, a taxa por ano e o limite de repetição medido em 20 voluntários públicos escaneados
  em vários aparelhos (`docs/VOLUMETRIA.md`). Conferida em Linux e dentro do IsiX 6.0.7 no servidor
  Mac, com o fantoma e um exame anterior dele no histórico: relatório com 3 páginas, frase da
  comparação no resumo, e a janela de texto longo com barra de rolagem funcionando.
- Teste dentro do IsiX roda sozinho toda segunda-feira, com a versão mais nova do IsiX.
  Em 28/12/2026 a rodada agendada não tinha aparecido até 12h UTC (o GitHub atrasa; a de 21/12 saiu às 19h) e foi
  acionada à mão: passou com o **IsiX 6.2.2** (medidas, hematoma em duas janelas e no 3D MPR, ASPECTS, volumetria e
  lesões com motor de mentira, botão do PACS simulado). `lesoes.yml -f etapa=motor` passou em Linux e no Mac.

- Aviso de segurança sobre a porta de comandos enviado pelo usuário ao autor do IsiX, por e-mail, em 20/11/2026.
- IsiX 6.0.7 (20/11/2026) adotou as duas sugestões do aviso: links sem porta de rede, com opção própria, e porta de comandos atendendo só o próprio Mac de fábrica. Guia ajustado.

- Pedido ao autor do IsiX atendido (18 e 19/11/2026): desde a 6.0.4 o link do botão do PACS
  funciona como está escrito (`ServerName`, `retrieveOnlyIfNeeded`, `then=Open`). O
  encaminhador de links deixou de ser necessário. Detalhes em `docs/PEDIDO-AO-ISIX.md`.
- Botão do PACS simulado no servidor Mac com o IsiX 6.0.6 (20/11/2026): com um PACS de teste e um
  link no formato do hospital, o IsiX buscou o exame, abriu-o sozinho e não buscou de novo no
  segundo clique; o complemento não abriu janelas a mais (`docs/FATOS-ISIX.md`).

- Volumetria (16/11/2026; números em `docs/VOLUMETRIA.md`):
  - o motor reproduz a referência nas estruturas grandes e tem ruído de 1 a 3 %, sem desvio, nas
    pequenas, em 8 voluntários públicos;
  - a mesma imagem dá volumes idênticos em Linux e em Mac com Apple Silicon (recorte de 12 cm);
  - o instalador funciona em Mac sem compilador;
  - o comando roda do começo ao fim dentro do IsiX com o exame de teste, e o mapa colorido abre ao
    lado do T1, no mesmo corte.

- Código no GitHub; testes em Linux e compilação em Mac a cada envio.
- Complemento carregado pelo IsiX 6.0.3 no servidor Mac, com os 14 comandos no menu.
- Abertura automática do exame que chega e janela de osso por ⌃⌥4, vistas em captura de tela.
- `mac/instalar.sh` e `mac/botao-pacs.sh` executados em macOS 27.
- Medidas conferidas dentro do IsiX pelo autoteste do complemento: 5 de 5, com o
  comprimento igual ao que o próprio IsiX mede.
- Protocolo de RM (seis séries na ordem) e comparação com exame anterior,
  exercitados no IsiX com exames de teste e vistos em captura de tela.
