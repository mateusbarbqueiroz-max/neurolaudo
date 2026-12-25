# Pendências

Atualizado em 23/12/2026.

## Situação do Mac

O Mac atual do usuário é antigo demais para o IsiX (que exige macOS 15 ou mais
novo). O Mac novo, onde a esposa dele vai trabalhar, chega por volta de
**4 de janeiro de 2027**. Antes disso, ele vai tentar o computador de um amigo.

Até lá, o único Mac disponível é o servidor do GitHub. Nele o complemento já é
compilado, instalado e exercitado dentro do IsiX (`docs/FATOS-ISIX.md`, seção
"Conferido no servidor Mac").

Em 24/12/2026 o usuário instalou o IsiX e o NeuroLaudo em um Mac emprestado com chip Intel e macOS 15 ou mais novo:
o complemento apareceu no Plugins Manager (primeira instalação fora do servidor, e a primeira em Intel). O uso à
mão das medidas nesse Mac está em andamento.

## Do usuário

| Pendência | Quando | Importância |
| --- | --- | --- |
| Instalar o IsiX e o complemento e testar o botão do PACS, seguindo `docs/GUIA-INSTALACAO.md` (IsiX 6.0.7 ou mais novo). Se o IsiX disser que o pedido não foi enviado, conferir no link se está escrito `StudyInstanceUID` (na transcrição de 15/11 veio `StudyInstancrUID`) | Quando houver um Mac com macOS 15+ (amigo ou Mac novo) | Alta: é o teste da Etapa 1 |
| Responder ao Thales (pedido 48 do IsiX, fechado por ele): só depois do teste do botão do PACS no hospital, item acima. O rascunho em inglês está na conversa de 18/12/2026; nada foi publicado | Depois do item acima | Média: ele pediu o teste dos links na versão nova |
| Medidas à mão, em um Mac Intel emprestado (24/12/2026): **índice de Evans e desvio da linha média aprovados pelo usuário**. Falta testar: o volume de hematoma no formato novo (três linhas em duas janelas, A x B x C x 0,52, no lugar da contagem de cortes; conferido no IsiX do servidor Mac com axial e coronal em duas janelas; e também na janela 3D MPR; falta o usuário repetir no Mac o caso em que uma linha não foi lida, com o IsiX 6.1.8 ou mais novo, e dizer se o corte do lado era MPR); o ASPECTS com dois exames abertos (abrir o painel em um, trazer o outro para a frente, marcar uma região e ver se o painel avisa que a mudança não foi guardada); o texto para o laudo | Enquanto houver o Mac emprestado; senão, no Mac novo | Média |
| Mandar ao Claude os nomes das séries do serviço: com os exames reais já no IsiX, abrir **Plugins > Database > Nomes das séries (para ensinar o NeuroLaudo)**, tocar em **Copiar** e colar na conversa. Junto, dizer como gosta de ver a RM de encéfalo e a TC de crânio na tela (quantas janelas e qual série em cada) | Quando o Mac novo chegar e os primeiros exames tiverem passado pelo botão do PACS. Dá para adiantar pelo OsiriX MD, com a página explicativa entregue na conversa de 20/11/2026 | Média: com isso o IsiX passa a abrir o exame do botão já arrumado para neuro, e os nomes não reconhecidos são ensinados ao NeuroLaudo |
| Conferir os valores das janelas de TC (encéfalo 40/80, AVC 40/40, subdural 75/215, osso 600/2800, angio-TC 200/700, partes moles 50/350) | Quando puder | Média |
| Ver os exemplos da volumetria (`docs/exemplo-volumetria.png`, `docs/exemplo-conferencia.png`, `docs/volumetria-no-isix.png`, `docs/exemplo-comparacao.png`, `docs/exemplo-texto-laudo.png`) e dizer o que mudar: estruturas, ordem, cores, palavras, frase para o laudo | Quando puder; não precisa de Mac | Média: é a hora mais barata de mudar |
| Instalar o motor de volumetria (Passo 8 do guia) e rodar em um T1 volumétrico e, com o Passo 9, num FLAIR; conferir o mapa colorido e contar o tempo que levou | Quando houver o Mac novo | Alta para a volumetria: é o primeiro teste em exame real |
| Se houver laudos do NeuroQuant de exames antigos, rodar a nossa volumetria nos mesmos exames e comparar | Depois do item acima | Média: mostra o quanto os dois métodos diferem |
| Em um paciente com dois exames com T1 3D (controle de demência, por exemplo), rodar a volumetria no exame antigo e depois no novo, e ver a página de comparação (Passo 8 do guia) | Depois dos dois itens acima | Média: é o primeiro teste da comparação em exame real |

## Do Claude

| Pendência | Depende de |
| --- | --- |
| Com a lista do comando Nomes das séries: ensinar ao NeuroLaudo os nomes "não reconhecidos" e configurar os protocolos de exibição do IsiX para neuro | a lista colada pelo usuário |
| Volumetria em exame real: ajustar o que o primeiro teste no Mac mostrar (tempo, memória, nomes de série) | teste do usuário no Mac novo |
| Volumetria: ver se as notas automáticas de qualidade cabem na memória do Mac novo e, se couberem, oferecê-las como conferência extra | Mac novo |
| Volumetria: ajustar a página de comparação com o exame anterior (palavras, estruturas, limites) | opinião do usuário e primeiro uso em exame real |
| Volumetria: medir o limite de repetição em idosos e em 1,5 T, se aparecer um banco público com exames repetidos nessas condições | dados públicos |
| Lesões no FLAIR: ajustar o que o primeiro uso em exame real mostrar (tempo, memória, qualidade do mapa) | teste do usuário no Mac novo |

## Feito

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
