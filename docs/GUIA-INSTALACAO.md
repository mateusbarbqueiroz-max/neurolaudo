# Guia: instalar o IsiX, ligar o botão do PACS e usar o NeuroLaudo

Tempo: cerca de 20 minutos. Nada aqui altera ou apaga o OsiriX MD.

**Em resumo**, para o dia da instalação:

1. Instale o IsiX, abra e responda às perguntas dele (Passo 1).
2. Feche o IsiX e copie para ele os servidores do OsiriX, com um comando (Passo 2). Se o OsiriX não está neste Mac, cadastre à mão.
3. Em **Ajustes… > Receptor DICOM**, ligue os links e o alerta (Passo 3) e passe o botão do PACS para o IsiX (Passo 4).
4. Feche o IsiX e instale o NeuroLaudo, com um comando (Passo 7).
5. Feche o OsiriX MD, clique no botão do PACS em um exame (Passos 5 e 6) e deixe `docs/atalhos.pdf` impresso ao lado.

O que eu conferi no código-fonte do IsiX: ele se registra para os links
`osirix://` e aceita todos os comandos de link do OsiriX, inclusive o de baixar
exames (`DownloadURL`).

O que conferi em Macs de verdade (servidores do GitHub, com macOS 26 e 27, um deles com chip da Apple, IsiX 6.2.2): refiz
este guia do começo em um Mac limpo, com os comandos exatamente como estão escritos. O IsiX abre em português, o complemento
se instala e carrega, os servidores do OsiriX passam para o IsiX, e o botão do PACS vai para o IsiX e volta. No lugar do
OsiriX MD havia um programa de mentira com o nome e os links dele. Com um **PACS
de teste** no lugar do PACS do hospital e um link no mesmo formato do seu (com
`ServerName` maiúsculo e valores entre aspas), o IsiX buscou o exame do fantoma,
abriu-o sozinho, já arrumado, e, no segundo clique, não buscou de novo. A tela que apareceu
está em `docs/botao-pacs-simulado.png`.

O que **não** conferi: o seu PACS, a rede do hospital e o OsiriX MD de verdade
no mesmo Mac. Esse teste é o seu.

## Passo 1 — Instalar o IsiX

1. Abra <https://github.com/ThalesMMS/IsiX-DICOM-Viewer-macOS/releases>.
2. Na versão mais recente (6.1.9 ou mais nova), abra **Assets** e baixe o
   arquivo `.zip` de **Apple Silicon** (tem `Apple-Silicon` no nome).
   Em um Mac com chip Intel, baixe o que tem `Intel-Macs` no nome. Nos dois casos
   é preciso o macOS 15 ou mais novo.
3. Dê dois cliques no `.zip`. Arraste **IsiX DICOM Viewer** para a pasta
   **Aplicativos**.
4. Abra o IsiX e responda ao que aparecer. Enquanto há uma pergunta aberta, os menus ficam desligados:
   - abrir um programa baixado da internet: confirme;
   - **Escolha onde armazenar seu banco de dados**: clique em **Escolher a pasta…**, e não em **Usar documentos**. Se o iCloud
     deste Mac guarda as pastas Mesa e Documentos, os exames dos pacientes iriam para a nuvem. Aperte **⇧⌘H** (abre a sua
     pasta pessoal), clique em **Nova Pasta**, escreva `Exames`, clique em **Criar** e depois em **Abrir**;
   - **Gostaria de ativar a verificação automática de atualizações?**: responda;
   - acesso à rede local (pergunta do macOS, que pode vir só na segunda vez que o IsiX abre): permita, senão o IsiX não
     alcança um PACS na mesma rede do Mac;
   - trazer os exames do OsiriX ou do Horos, se houver um deles neste Mac: responda que não. Dá para importar depois, e o
     IsiX não abre nem altera o banco do outro programa.

O IsiX cria um banco de dados próprio (pasta `IsiX Data`, dentro da pasta escolhida). Para ele não encher o disco, veja
**Para o disco não encher**, no Passo 7.

Use a 6.1.9 ou mais nova: o NeuroLaudo precisa dela, e o instalador confere. A partir da 6.0.4 o IsiX passou a entender o link do
botão do PACS como o OsiriX MD, e na 6.0.7 os links deixaram de abrir uma porta
de rede (os dois foram pedidos nossos ao autor, atendidos em 19 e 20/11/2026).

## Passo 2 — Cadastrar o servidor do hospital no IsiX

O botão do PACS deste hospital manda o link no formato abaixo. Ele diz "busque
este exame no servidor tal, por DICOM, e depois abra":

```
osirix://?methodName=Retrieve&retrieveOnlyIfNeeded=yes&ServerName=XXX&filterKey=StudyInstanceUID&filterValue=XXX&then=Open
```

Por isso o IsiX precisa conhecer o servidor, como o OsiriX MD conhece.

**Jeito rápido**, no Mac em que o OsiriX já funciona, com a VPN ligada. Cole no Terminal:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/mateusbarbqueiroz-max/neurolaudo/main/mac/conferir-pacs.sh)
```

Ele não muda nada: mostra os servidores do OsiriX e do IsiX, testa a ligação com cada um e diz o que está diferente. O texto
já fica copiado; cole-o na conversa com o Claude e em mais nenhum lugar, porque tem endereços do hospital. Se aparecer só uma
linha começada por `curl:`, o Mac está sem internet. Para o IsiX ficar
igual ao OsiriX (servidores, AE Title e porta), feche o IsiX e rode:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/mateusbarbqueiroz-max/neurolaudo/main/mac/conferir-pacs.sh) copiar
```

**À mão:**

1. No OsiriX MD, abra **Preferências > Locations** e anote do servidor do
   hospital: nome, endereço, AE Title e porta.
2. Ainda no OsiriX MD, em **Preferências > Listener**, anote o AE Title e a
   porta do próprio OsiriX.
3. No IsiX, em **IsiX DICOM Viewer > Ajustes… > Locais**, crie o servidor com os mesmos dados.
   Use o **mesmo nome** do OsiriX MD: é por ele (ou pelo AE Title do servidor)
   que o IsiX acha o servidor que o link pede.
4. No IsiX, em **Ajustes… > Receptor DICOM**, use o mesmo AE Title e a mesma porta
   que o OsiriX usa. O servidor do hospital só entrega exames a quem ele conhece
   por esse nome.
5. **Mac novo:** passe à informática do hospital o **AETitle**, o **Nº da porta** e o **Endereço(s)** dessa mesma tela. O PACS
   só entrega a quem está cadastrado: sem isso, o IsiX pergunta pelo exame, o servidor aceita, e nenhuma imagem chega.

Para conferir um servidor, escolha-o em **Ajustes… > Locais** e clique em **Verificar**: a linha dele diz o motivo quando falha.

## Passo 3 — Ligar os links

Os itens abaixo ficam no fim da tela **Receptor DICOM**. Se ela passar da borda de baixo do monitor, arraste-a para cima pela
barra de título.

1. No IsiX, em **Ajustes… > Receptor DICOM**, marque **Abrir os links
   [ isix:// , horos:// , osirix:// ]**. Vale na hora.
2. Deixe desmarcado **Ativar o servidor HTTP XML-RPC na porta**: é uma porta
   de comandos para outros computadores, e o botão do PACS não precisa dela.
3. Na mesma tela, deixe desmarcado **Modo servidor**: ele esconde a lista de exames quando o IsiX abre.
4. Marque **Mostrar um alerta quando uma ordem XML-RPC ou URL falhar**. Vem desmarcado, e sem ele o botão do PACS que falha
   não mostra nada.

Se esquecer o item 1, nada se perde: no primeiro clique no botão do PACS o IsiX
pergunta **Devo ativá-lo agora?**. Clique em **Ativar** (Enter responde **Não**) e ele busca o exame em seguida.

## Passo 4 — Passar o botão do PACS para o IsiX

Com o OsiriX MD instalado, os dois disputam o botão. Quem decide é uma lista do próprio IsiX:

1. Em **Ajustes… > Receptor DICOM**, clique em **Abrir links com o IsiX…**, à direita de **Mensagens XML-RPC e esquema de
   URL**. A lista mostra cada tipo de link e o programa que o abre hoje. O do botão do PACS é o `osirix://`.
2. **Marcado**, o botão do PACS abre o IsiX. **Desmarcado**, ele volta para o OsiriX MD. Vale na hora, sem reiniciar nada.
3. Clique em **Concluído**.

O OsiriX MD pode tomar os links de volta quando abre. O menu **Ao iniciar, se outro aplicativo abrir esses links**, na
mesma lista, diz o que o IsiX faz nesse caso:

- **Perguntar** (o de fábrica): ao abrir, o IsiX mostra o aviso **Outro aplicativo abre os links do IsiX DICOM Viewer**, com
  **Tornar o IsiX o padrão** e **Agora Não**;
- **Tornar o IsiX o padrão sem perguntar**;
- **Não fazer nada**.

O IsiX só devolve o link ao programa de quem o tomou. Se desmarcar não adiantar (por exemplo, porque o OsiriX MD foi
instalado depois do IsiX), cole no **Terminal** (⌘ + espaço, digite `Terminal`, Enter) e aperte Enter:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/mateusbarbqueiroz-max/neurolaudo/main/mac/botao-pacs.sh) osirix
```

## Passo 5 — Antes de testar

Feche o OsiriX MD: os dois programas usam a mesma porta DICOM e não podem ficar
abertos juntos.

## Passo 6 — Testar o botão

No PACS do hospital, abra um exame e clique no botão do OsiriX.

O que pode acontecer:

| Resultado | O que significa |
| --- | --- |
| O exame começa a chegar e abre sozinho logo que chega a primeira série, com todas as séries na coluna da esquerda; as outras continuam chegando | Funcionou (é o que se vê em `docs/botao-pacs-simulado.png`). Quem abre é o próprio IsiX. Com o complemento (Passo 7), as séries são arrumadas sozinhas quando o exame para de chegar. |
| Clicar de novo no mesmo exame | Abre sem buscar de novo, porque o exame já está completo no Mac. |
| Pergunta **Devo ativá-lo agora?** | Os links estavam desligados (Passo 3). Clique em **Ativar**: o exame é buscado em seguida. |
| Nada acontece | Falta o item 4 do Passo 3. Marque e clique de novo: o aviso diz o motivo. |
| Aviso de servidor não encontrado | O nome do servidor em Ajustes… > Locais não é o mesmo do OsiriX MD (Passo 2). |
| Aviso de que o pedido não foi enviado | O link pede algo que o IsiX não consegue buscar. Me avise, sem mandar o número do exame. |
| Aviso de que nada foi encontrado ou de falha na consulta | O servidor recusou o IsiX. Confira o AE Title e a porta do Passo 2. |
| **Não há rota…** ou tempo esgotado | O IsiX não alcança o servidor. Confira a VPN e use **Ajustes… > Locais > Verificar**: a linha dele diz o motivo. Depois rode o comando do jeito rápido do Passo 2 e me mande o texto. |
| Aviso de que nenhuma imagem chegou em 30 segundos | O servidor aceitou o pedido e ainda não entregou nada. Se o exame nunca aparece na lista, o hospital não conhece este Mac (Passo 2, item 5). |
| Abre o OsiriX | O Passo 4 não pegou. |

## O que eu preciso que você me conte

1. O que aconteceu no Passo 6.
2. Os **nomes das séries** dos seus exames de rotina (RM de encéfalo e TC de
   crânio), como aparecem na lista do visualizador, por exemplo `AX FLAIR`,
   `DWI b1000`, `ADC`, `SWI`, `SAG T1 MPRAGE`. São nomes de protocolo, não
   dados de paciente. Preciso deles para o IsiX já abrir o exame arrumado para
   neuro. Com o IsiX em uso, o jeito mais fácil é o menu **Plug-ins > Banco de dados >
   Nomes das séries (para ensinar o NeuroLaudo)**: ele junta os nomes de exame e
   de série do banco, sem dados de paciente, e o botão **Copiar** leva o texto
   para colar na conversa.

## Passo 7 — Instalar o complemento NeuroLaudo

Com o IsiX fechado, cole no Terminal (o mesmo comando atualiza uma instalação antiga):

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/mateusbarbqueiroz-max/neurolaudo/main/mac/instalar.sh)
```

No fim ele diz a versão: é a data em que foi publicada (2027.1.1 é a de 1º de janeiro de 2027). Em uma atualização, diz também qual
era a antiga. A mesma data aparece no gerenciador de plug-ins do IsiX e no alto da ajuda do NeuroLaudo.

Abra o IsiX. Em **Plug-ins > Gerenciador de plug-ins...** deve aparecer o NeuroLaudo. Os comandos
ficam em quatro submenus de **Plug-ins**: **Filtros de imagem** (janelas de TC, volumetria, lesões),
**Ferramentas de ROI** (medidas, escalas, texto para o laudo), **Banco de dados** (séries, comparação,
concluir, opções) e **Outros** (painel e ajuda). Com o IsiX em inglês: Image Filters, ROI Tools,
Database e Others.

No dia a dia o menu não é necessário: tudo tem uma tecla. A folha para imprimir é
[`docs/atalhos.pdf`](atalhos.pdf); a explicação de cada tecla está em [`docs/ATALHOS.md`](ATALHOS.md).

### Um exame, do começo ao fim

1. **Abra o exame** (botão do PACS ou dois cliques na lista). As séries abrem lado a lado, na ordem do
   protocolo da região: encéfalo, coluna, sela, angio, órbitas, face, ouvidos ou pescoço, em RM ou TC. A
   mesma sequência fica sempre no mesmo lugar. Se houver exame anterior, neste Mac ou no PACS, um aviso dá a data.
   As sagitais começam na linha média e as axiais no primeiro corte. Na coluna abre o T2 que o aparelho adquiriu, e não o 3D ou a
   reformatação dele: **K** abre o resto.
   Na coluna com o axial em partes (cervical e torácica, metade de cima e metade de baixo), só a primeira parte abre, com o
   sagital e o T1 dela, e o aviso diz quantas são. **K** passa para a parte seguinte nas mesmas janelas.
   Se você passou a outro paciente enquanto ele chegava, as janelas dele esperam: só abrem quando o outro sair da tela. Séries
   que chegam depois, com o exame já arrumado, são avisadas pelo nome.
2. **N T** copia a linha da técnica e a do exame anterior. Cole no Laudite.
3. **U** põe o exame anterior ao lado, na mesma sequência e no mesmo corte, com as duas rolando juntas.
   **⌘→** e **⌘←** passam os dois para a sequência seguinte ou a anterior. **U** de novo volta.
   No MPR, **U** compara no ponto em que a cruz está. No crânio, com cortes finos nos dois exames, entra ao lado o MPR do anterior, no mesmo
   ponto e na mesma inclinação ([abaixo](#o-mpr-dos-dois-exames-lado-a-lado)); nos outros casos, a série de onde o MPR veio. **U** de novo
   volta ao MPR.
   Se o anterior não tem essa sequência, entra a mais parecida do mesmo plano (o T1 sem contraste ao lado do T1 com contraste, o T2
   ao lado do FLAIR) ou, sem ela, a primeira que os dois exames têm. O aviso diz o que faltou e o que entrou no lugar.
   Na coluna, o nível vem do sagital: o NeuroLaudo compara as vértebras dos dois exames e acha a diferença de altura entre eles,
   porque o paciente nunca deita no mesmo lugar. Com o axial em partes, entra a parte do anterior que cobre o seu corte. Os dois
   seguem juntos de um disco para o outro, mesmo que cada exame tenha os blocos com a sua inclinação. Leia o aviso: **"em nível
   aproximado: confira"** quer dizer que há dúvida, comum na torácica (as vértebras se parecem) e nas séries finas, como as dos
   ouvidos; ele também diz quando o anterior não tem corte naquele nível. No crânio, se o gantry ou a cabeça estava em outra
   inclinação, o nível é o do meio da imagem, e o aviso diz de quantos graus é a diferença: na frente e atrás os cortes não são os
   mesmos. Se os dois não estiverem no mesmo lugar, clique em **Sincronizar** (o cadeado da barra do IsiX) para soltar, role um
   deles até o corte certo e clique de novo: daí em diante vale a sua posição.
   Se o anterior só está no PACS, **U** o traz: siga lendo, e ele entra ao lado quando terminar de chegar.
   Só conta como anterior o exame da mesma parte do corpo: a cervical não é comparada com a lombar, nem a angio
   arterial com a venosa. Dois exames com menos de uma hora entre eles são da mesma sessão, e nenhum é o anterior.
   O botão do PACS no exame antigo também serve: o IsiX fecha as janelas para abri-lo, e o NeuroLaudo põe
   de volta o exame que você lia, com o antigo ao lado. **U** devolve o exame inteiro, cada série no corte
   em que estava. Para ver só o antigo, clique no botão mais uma vez.
4. **Y** abre o MPR com a cruz no ponto em que está o ponteiro. Viu algo no FLAIR? Deixe o ponteiro em cima e aperte **Y**: como cortes de
   5 mm não dão MPR, abre o do T1 3D do mesmo exame (o com contraste, se houver), no mesmo ponto. Na TC, abre o da série fina. **Y** de novo
   volta às séries, todas no corte em que a cruz ficou. O MPR continua pronto atrás delas: o **Y** seguinte, em outro ponto, é imediato.
   Se a TC foi feita com o gantry inclinado, o IsiX pergunta antes se corrige a inclinação. Responda **Sim** e marque **Não perguntar
   novamente**: daí em diante ele corrige sempre. Com **Não**, os planos sairiam distorcidos, e o NeuroLaudo fecha o MPR.
   As letras são as mesmas dentro do MPR: **G** mede, **U** compara, **N** mostra as outras.
5. **Meça**: tecla **L** (ferramenta de comprimento do IsiX), desenhe e aperte **G**. O número já fica
   copiado, e a frase entra no texto do exame.
6. **F** copia todas as frases do exame, na ordem do laudo.
7. **N X** conclui: se alguma série que mostra algo diferente não foi aberta, avisa uma vez; copia as frases
   que ainda não foram copiadas, fecha as janelas do paciente e volta ao programa do laudo. Na lista de
   exames do IsiX, a coluna **Estado** passa a dizer "ditado": o que foi aberto e não concluído fica à vista.
   Se o paciente tem outro exame do dia na tela (encéfalo e cervical, por exemplo), só o que você lia é fechado:
   o outro fica, já arrumado, para o laudo seguinte. Se você trabalha pela lista, ela já fica com o próximo por laudar
   marcado, e **Enter** ou **⌃⌥P** o abre. O NeuroLaudo pula os que já estão "ditado", os antigos de quem tem exame mais novo e os
   de mais de três dias antes do que você acabou de laudar; quando a lista acaba, volta ao começo dela.
   Outro **N X** logo em seguida, com mais um exame na tela, pergunta antes: o segundo toque pode ter sido engano, e o exame
   ficaria como "ditado" sem laudo. Se o aparelho mandar mais imagens de um exame que você já concluiu, ele não volta sozinho
   para a tela, mas um aviso diz de quem é.
8. **N Z** traz de volta o exame que estava aberto antes, do mesmo jeito: serve para o que foi concluído cedo
   demais e para o que um link do PACS tirou da tela. Repita para alternar entre os dois. Sem exame na tela,
   use **⌃⌥Z** na lista de exames do IsiX.
9. **N P** passa ao próximo por laudar da lista do IsiX sem concluir o que está na tela: serve para o exame que vai
   esperar (falta uma sequência, falta o pedido). **N Z** volta a ele. O aviso diz o nome do paciente que abriu, só na
   tela: confira se é o mesmo do laudo antes de ditar. Exame que ainda não tem imagens neste Mac é pulado até elas chegarem.

**N N** abre um painel fixo com as frases, a técnica e todos os comandos por clique. Ele flutua também
sobre o Laudite e some quando não há exame na tela. Encostado em um lado da tela, ele não cobre as imagens:
elas ficam ao lado dele. Arraste-o para o lado (ou o monitor) que preferir. Ele, as escalas e o ASPECTS abrem onde você os deixou;
se você muda de monitores (em casa e no hospital, por exemplo), há um lugar guardado para cada conjunto.

### O MPR dos dois exames lado a lado

No crânio (encéfalo, sela, órbitas, ouvidos), com cortes finos nos dois exames (um T1 ou um FLAIR 3D, uma TC de 1 mm): leve a cruz do MPR até
a lesão e aperte **U**. O MPR do exame anterior abre ao lado, no mesmo ponto, na mesma inclinação e no mesmo tamanho, mesmo que a cabeça
estivesse em outra posição naquele dia. Com a comparação das séries já na tela, **Y** sobre a lesão abre os dois de uma vez.

- **O que você faz em um, o outro acompanha:** levar a cruz, girar as linhas, a roda do mouse, o zoom, os dois cliques que enchem a janela
  com um plano, o MIP ou a média e a espessura do corte. Brilho e contraste são de cada um.
- **Meça nos dois** e aperte **G**: a frase sai com a comparação.
- **Y** volta às duas séries, no ponto da cruz, e de novo aos dois MPR. **U** fecha o anterior, e o seu MPR volta ao tamanho de antes.
- **Outra sequência:** volte às séries (**Y**) e aperte **⌘→**. Os MPR da sequência que saiu fecham; **Y** abre os da que estiver na tela.
- **Não precisa ser a mesma série.** Se o anterior só tem o T1 3D sem contraste, ou feito em outro plano, é ele que entra. O aviso diz
  qual dos dois tem contraste, para um realce não parecer novo. Na TC, serve a série fina com qualquer filtro.
- **Se não dá**, porque o anterior não tem cortes finos ou porque o NeuroLaudo não consegue alinhar os dois com segurança, o aviso diz, e
  entram as séries, no ponto da cruz. No pescoço e na coluna são sempre as séries: ali cada parte se move por si.
- O alinhamento é o do crânio inteiro. O que mudou de lugar dentro dele (efeito de massa, ventrículos, cirurgia) aparece deslocado.

**Um clique a menos ao medir no outro MPR.** De fábrica, o primeiro clique em uma janela do IsiX que não é a ativa só a ativa, e a linha só
começa no segundo. Para medir direto, abra **Ajustes… > Visualizadores** e desmarque, em **Mouse e interação**, **O primeiro clique num
visualizador inativo apenas o ativa**. Vale também para as séries.

### Do seu jeito

- **A ordem das janelas.** Feche as séries que não quer ver de início, arraste as outras para o lugar que
  prefere (ou troque a série de uma janela pela miniatura) e aperte **N O**: os próximos exames daquele
  tipo abrem assim, e **K** abre o resto. **N O** de novo volta à arrumação de fábrica.
- **DF Star ou Sabin.** **N D** troca o formato das frases; a escolha fica guardada e vale também para
  o que já foi medido.
- **Opções no painel (N N):** arrumar o exame sozinho; números 1 a 6 como janelas de TC; fechar o
  paciente anterior ao abrir outro (vem desligada); trazer sozinho o exame anterior do PACS (vem desligada:
  poupa a espera do U, mas cada exame aberto puxa mais um pela rede); teclas ⌃⌥ também com o Laudite na frente (abaixo).
- **Sem tirar o cursor do laudo.** Ligue no painel **Teclas ⌃⌥ também com o Laudite na frente**. Daí em diante, com o IsiX
  aberto, ⌃⌥ e a letra valem enquanto você dita: **⌃⌥U** põe o anterior ao lado, **⌃⌥Y** abre o MPR no ponto em que está o ponteiro,
  **⌃⌥T** copia a técnica, **⌃⌥X** conclui, **⌃⌥P** abre o próximo da lista: dá para laudar um exame atrás do outro sem clicar em nada.
  Escalas (**⌃⌥E**) e ASPECTS (**⌃⌥A**) recebem as notas pelo teclado, Enter copia, e o cursor volta ao laudo. Vem desligada:
  se alguma dessas teclas já fizer algo no Laudite ou em outro programa, desligue.

### Imagens e Laudite lado a lado (do próprio IsiX)

Em um monitor largo, as imagens podem ocupar só uma parte da tela, com o Laudite aberto no resto: clique em uma
imagem e escolha **Visualizador 2D > Área da tela > Dois terços à esquerda** (ou outra opção da lista). Vale para
todos os exames seguintes. **Tela inteira** volta ao normal.

Com os dois à vista, dite no Laudite e passe os cortes com a **roda do mouse**, com o ponteiro sobre a imagem e sem clicar: as
séries rolam juntas e o cursor continua no texto. Na coluna, T1 e T2 seguem juntos também de um disco para o outro, embora cada
bloco do axial tenha a sua inclinação; sozinho, o IsiX deixa um deles parado no disco anterior.

A série que você abre em uma janela (clique na miniatura) entra onde você estava naquele plano. Do T2 para o T1 axial, fica no
mesmo disco; do sagital para o axial e de volta, cada um volta ao seu corte, e as outras janelas não saem do lugar.

### Mais de um monitor

Com dois monitores, o IsiX deixa a lista de exames em um e abre as imagens no outro; com três, usa os outros dois. Para mudar,
abra **Ajustes… > Janelas e telas**: **Banco de dados** diz em que monitor fica a lista, e **Visualizadores 2D**, quais recebem
imagens.

**O laudo no monitor da lista, as imagens no outro** (como vem de fábrica):

- o laudo continua à vista, também em tela cheia, e com ele o que estiver aberto ao lado, como a página do PACS. Sem o NeuroLaudo, o
  IsiX põe a lista por cima a cada exame que chega e a cada clique em uma imagem;
- para ver a lista, clique no ícone do IsiX no Dock ou, com **⇧** apertada, no botão **Banco de dados** da barra das imagens (sem ⇧, ele
  também fecha as imagens; em um monitor estreito, ele fica no **»** da direita). Ela sai da frente quando você abre um exame ou volta ao
  laudo. Com o laudo em tela cheia e imagens abertas, o Dock só traz as imagens: use o botão;
- os avisos, as escalas e o painel de teclas aparecem no monitor das imagens;
- o MPR (**Y**) cobre as séries no monitor delas, e o laudo continua à vista no outro;
- se o monitor das imagens fica em pé, **U** põe os dois exames um em cima do outro, com o atual em cima: lado a lado, cada um seria uma
  tira.

**Imagens nos dois monitores** (ligue **Visualizadores 2D** também no da lista):

- o exame abre repartido entre eles, e a primeira série fica ativa no da esquerda;
- um clique em uma imagem só muda o monitor em que você clicou: o laudo que está por cima das imagens do outro continua ali;
- o MPR (**Y**) cobre as séries de um dos monitores; as do outro continuam à vista. **Y** em outro ponto delas leva a cruz até lá; no mesmo
  ponto, volta às séries;
- **U** põe os dois exames lado a lado no monitor em que você estava lendo, e o outro continua com as séries dele. Se o laudo está por
  cima das imagens de um dos monitores, os dois exames vão para o outro. Com dois
  monitores em pé, cada exame ocupa um: o atual à esquerda, o anterior à direita. Se você lia na tela menor (a do MacBook, por
  exemplo) e há uma bem maior, os dois vão para a maior. **U** de novo devolve tudo ao lugar;
- **N O** guarda a arrumação dos dois monitores.

### Exames do dia já no Mac, sem esperar (do próprio IsiX)

O IsiX pode buscar sozinho os exames novos no PACS, com o anterior de cada um. Quando você abre, já está tudo no Mac. Só dá
para ligar depois que o IsiX alcançar o PACS (Passo 2). **Combine antes com a informática do hospital**: é uma consulta a
cada poucos minutos e traz exames que talvez não sejam seus. Escolha só as modalidades e o período de que precisa.

1. Abra **Rede > Janela de consulta/recuperação automática…** e clique no **cadeado**, no alto à direita. Ele pede a senha
   do Mac.
2. Em **Nós DICOM**, marque o servidor do hospital. Escolha o período (**Hoje**, por exemplo) e as modalidades (**CT**, **MR**).
3. No lugar de **Não atualizar**, escolha **Atualizar a cada 5 minutos** e marque **Recuperação automática**.
4. Em **Configurações**, escolha **O estudo anterior** e **da mesma modalidade**.
5. Feche a janela: a busca continua. Quando você fecha e abre o IsiX, ela só recomeça depois que essa janela é aberta uma vez.
   Para recomeçar sozinha, marque em **Ajustes… > Locais**: **Reiniciar as configurações de consulta e recuperação automática
   do DICOM, na inicialização**.

Com a busca ligada, os exames que chegam ficam na lista e o NeuroLaudo não abre nenhum sozinho; o botão do PACS continua
abrindo o exame pedido.

Conferi a busca, a janela fechada e o recomeço com um PACS de teste; a configuração foi feita por comando, não pela janela,
porque o servidor de testes não me dá a senha do cadeado.

### Para o disco não encher (do próprio IsiX)

Todo exame que chega fica guardado neste Mac. De fábrica, o IsiX só começa a apagar os antigos quando resta 1 GB livre, e nunca
apaga um exame com marcas: quem mede em quase todo exame enche o disco. Uma vez, em **Ajustes… > Banco de dados**, na parte
**Limpeza automática de banco de dados**:

1. Marque **Não aberto durante o último:** e escolha **Duas semanas**.
2. Só depois marque, à esquerda, **Excluir estudos nestas condições**: antes do item 1, o IsiX desmarca essa caixa sem avisar.
3. Em **Se o espaço livre no disco for menor que:**, escolha **10 %**. É a reserva, para o caso de o disco encher antes.
4. Desmarque **Não excluir um estudo com comentários, laudo, ROIs ou imagens-chave**.

O exame anterior fica enquanto o atual do mesmo paciente for recente. Sai só a cópia deste Mac, com as marcas feitas nela; a do
hospital não muda. Para guardar um caso, arraste o exame da lista para o álbum **Casos interessantes**: o que está em um álbum
não é apagado, nem o que foi bloqueado na coluna **Bloquear** da lista.

Quando apaga, o IsiX avisa, no máximo uma vez por hora, e esse aviso não tem como ser desligado: clique em **OK**. Em um plantão cheio,
conte com um por hora a partir da terceira semana. Um exame que chega com ele na tela abre depois do **OK**; até lá, o NeuroLaudo
escreve na parte de baixo da tela que o exame está esperando. Se incomodar, desfaça os itens 1 e 2: o IsiX só apagará, e só avisará,
com o disco quase cheio. Para ver antes o que sairia, sem apagar nada: **Arquivo > Arquivos e manutenção > Visualizar limpeza
automática…**.

Dois cuidados do macOS com esses exames, em **Ajustes do Sistema**:

- **Privacidade e Segurança > FileVault**: confira se está ativado. Sem ele, quem ficar com o Mac consegue ler os exames.
- **Geral > Time Machine > Opções…**, se você faz cópia de segurança: clique em **+**, escolha a pasta `Exames` e **Excluir dos
  Backups**. Sem isso, a cópia guarda também os exames já apagados daqui.

### MIP na hora (do próprio IsiX)

Com **Option** apertado, gire a roda do mouse sobre uma série fina: o corte engrossa em MIP, útil na angio-TC e na angio-RM.
Gire ao contrário para voltar ao corte original. O modo fica em **Slab espesso**, na barra do IsiX: para o SWI, troque o MIP
por **MinIP** (projeção de intensidade mínima), em que as veias e as micro-hemorragias aparecem.

### As medidas

**G reconhece a medida** pelo que você desenhou: tamanho de lesão, índice de Evans, desvio da linha
média (uma linha na linha média e um ponto no septo pelúcido), descida das tonsilas, índice do corpo caloso, ângulo
caloso, Cobb, densidade ou ADC de uma área. Hematoma e estenose têm tecla própria.

Com mais de uma lesão no corte, **G** mede uma por vez, a começar pela última que você desenhou. Uma linha que não passa
pela lesão não entra na medida, nem que esteja em outra janela, e o aviso diz que ela ficou de fora. Para escolher você
mesmo, selecione as linhas de uma medida (clique na primeira e **Shift** com clique nas outras).

As ferramentas são as do IsiX, cada uma com a sua tecla: **L** comprimento, **P** ponto, **A** ângulo, **E** oval. Um clique em
cima de uma marca, ou do rótulo dela, move a marca em vez de desenhar outra: comece um pouco ao lado ou aumente o zoom.

**Lesão.** Uma ou duas linhas no maior corte dão "Lesão: medindo 2,6 x 2,0 cm."; mais uma em outro
plano dá as três medidas e o volume.

- **Faltou um eixo?** Desenhe-o e aperte **G** de novo: ele entra na mesma lesão.
- **Ficou ruim?** Apague as linhas, desenhe outras no mesmo lugar e aperte **G**: a medida nova toma o lugar da antiga no
  texto, e o aviso diz qual saiu. Apagar sem medir de novo não tira a frase: para isso, o **✕** ao lado dela no painel.
- **Mediu em separado o que era uma lesão só?** Selecione as linhas e aperte **G**.
- **Tomou por lesão o que era outra medida?** Use a letra dela, com as linhas todas desenhadas (**N I** Evans, **N H**
  hematoma, **N M** linha média, **N C** corpo caloso): a frase da lesão sai do texto.

**Com o exame anterior ao lado (U)**, meça a lesão nos dois e aperte **G** uma vez: a frase sai com o valor de
hoje e o de antes ("Lesão: medindo 2,6 x 2,0 cm. No exame de 10/01/2026: 2,3 x 1,9 cm.").

**Volume de hematoma (N H), A x B x C x 0,52.** No corte de maior hematoma, desenhe os dois eixos,
perpendiculares; em outro plano (coronal ou sagital do mesmo exame), a altura. As três linhas podem estar
em janelas diferentes, com qualquer uma ativa, inclusive no MPR 3D, desde que os planos medidos
continuem à mostra. Se não achar três linhas, a mensagem diz quantas encontrou em cada série; se duas
não forem perpendiculares, aparece um aviso.

**Estenose carotídea (N S), NASCET.** Uma linha na menor luz e outra no calibre distal da carótida interna.
Escreve o lado e a faixa (menor que 50%, 50-69% ou 70-99%). Se as medidas sugerem suboclusão, a frase sai
sem porcentagem.

**Índice do corpo caloso (N C).** No sagital médio, quatro linhas: o maior diâmetro anteroposterior e as
espessuras do joelho, do corpo e do esplênio. A soma das três dividida pelo diâmetro (Figueira et al., 2007).

**Ângulo caloso (G ou N C).** No coronal perpendicular à linha CA-CP, na altura da comissura posterior, com a
ferramenta **Ângulo** do IsiX (tecla **A**): três cliques, com o vértice, na linha média, no segundo. A frase diz se
está reduzido (abaixo de 90°; Ishii et al., 2008). Num T1 3D, faça esse coronal no MPR:

1. No sagital do MPR, gire o eixo até o coronal ficar perpendicular à linha CA-CP e arraste-o até a comissura posterior.
2. Dê **dois cliques no coronal**: ele ocupa a janela toda e as linhas dos eixos somem. É preciso, porque um clique em
   cima de um eixo gira o eixo em vez de marcar o ponto, e o vértice cai justo ali. (A barra de espaço também as esconde.)
3. Tecla **A**, três cliques e **G**.

Se o coronal estiver inclinado mais de 20° em relação ao da mesa, aparece um aviso: pode ser o coronal do hipocampo.

**Tonsilas cerebelares (G).** No sagital médio, uma linha do básion ao opístio (linha de McRae, tecla **L**) e um ponto na
ponta da tonsila mais baixa (tecla **P**). Em vez do ponto, vale outra linha, da ponta da tonsila até a primeira, em T. A frase
diz quantos milímetros a tonsila está abaixo ou acima da linha. A referência aparece só na tela: até 3 mm abaixo, normal; de 3 a
5 mm, limítrofe; acima de 5 mm, patológico (Aboulezz et al., 1985). Vale também no sagital do MPR, com os mesmos dois cliques
para ampliar.

**Densidade ou ADC de uma área (G).** Uma oval (tecla **E**; ela cresce do centro para fora) ou outra área fechada. Na TC sai a
densidade média, em UH; no mapa de ADC, o ADC médio em 10-3 mm²/s. Desenhe outra igual no lado contralateral e aperte **G**: sai
a comparação ("ADC médio de 0,45 x 10-3 mm²/s (0,80 no lado contralateral; razão de 0,56)"). A primeira desenhada é a da lesão,
e o NeuroLaudo escreve em cada marca o que ela é: **Área medida** ou **Lado contralateral**. As duas só são comparadas se
estiverem no mesmo lugar dos dois lados da cabeça, que pode estar torta; se não, cada uma sai sozinha.

- O valor fica copiado, para colar no meio da frase. Não entra no texto do exame, porque o NeuroLaudo não sabe de que é a área.
- Nas outras sequências e nos mapas de perfusão, o número sozinho não diz nada: sai só a razão entre os dois lados.
- Cada aparelho grava o mapa de ADC em uma unidade; o NeuroLaudo a deduz pelos valores da série inteira. Se não a reconhece,
  avisa, e também sai só a razão.
- No MPR, leia a média na própria marca: ali o IsiX não deixa o complemento ler os pixels.

**Cobb (G).** Na coluna, no coronal ou no sagital, uma linha em cada platô (tecla **L**), ou a ferramenta **Ângulo de
Cobb** do IsiX, que fica na seta ao lado das ferramentas, na barra: quatro cliques, dois em cada platô. Uma curva grande
passa de 90°. Fica copiado só o número; a frase entra no texto do exame, e a segunda curva vira "Curvatura 2". Na RM e na
TC, um aviso lembra que o exame é feito deitado e que, em pé, a curvatura costuma ser maior.

**Outros ângulos** (clivo-axial, lombossacro): ferramenta **Ângulo** e **G**. Sai só o número, copiado, sem frase.

**Níveis da coluna (N R).** Com o sagital aberto, a imagem pede o primeiro disco: L5-S1 na lombar, C2-C3 na cervical, T12-L1 na
torácica. Dê **um clique em cada disco**, em qualquer ordem: o nome aparece ao lado de cada um. Daí em diante, todo corte
axial do exame traz no alto o nível em que está: "L4-L5" no disco, "L4" no corpo da vértebra.

- **O primeiro disco não é o que a imagem pediu?** **↑** e **↓** trocam o nível de todos, também na vértebra de transição;
  **C**, **T** e **L** passam para a região cervical, torácica ou lombar.
- **Errou?** **⌫** desfaz o último clique. Um clique na altura de um disco já marcado o acerta, e dá para arrastá-lo.
- **Terminou?** **Enter**, **N R** de novo ou, direto, um clique no axial. **Esc** desiste do que foi marcado agora.
- Se a distância entre dois discos sugere que faltou um, um aviso diz entre quais, e os níveis que dependem dele saem com
  "?" ("L3-L4?") até você marcá-lo.
- **Coluna em duas séries sagitais** (cervical e torácica, por exemplo): marque cada parte na janela dela. **C**, **T**, **L**,
  **↑** e **↓** valem para a janela da frente, e os nomes da outra não mudam. Se a distância entre as duas partes não fecha com a
  contagem, a imagem diz que elas não combinam e os nomes saem com "?": acerte a que estiver errada.
- Vale também no MPR: marque no sagital dele, e o axial, mesmo inclinado no disco, mostra o nível.
- Quem reconhece e conta os discos é você; o NeuroLaudo só dá os nomes. Eles ficam na tela, não no exame, e somem quando o
  IsiX fecha. Se o paciente foi reposicionado no meio do exame, o nível não aparece nas séries da outra posição, e um aviso
  diz isso.

**ASPECTS (N A) e escalas visuais (N E: Fazekas, GCA, MTA, Koedam).** Você dá as notas, com o mouse ou o
teclado; o NeuroLaudo não mede nada, só escreve a frase. No ASPECTS, escolha também o lado (**D** ou **E**): sem ele, a
frase sai com "___". Cada nota entra na hora no texto do exame, e o painel
fecha sozinho quando você passa para outro paciente. A referência do MTA para a idade aparece na janela e não
vai para o texto.

### O texto para o laudo

As frases seguem o formato das máscaras do DF Star ou do Sabin. Medir de novo troca a frase do
mesmo tipo. Os avisos aparecem na tela e não vão para o texto. O texto não é gravado: some quando o IsiX
fecha. Confira sempre cada frase antes de assinar o laudo.

A técnica sai do que o exame informa (aparelho, sequências, contraste); o que ele não informa fica como
"___". O contraste também fica assim quando o nome do exame diz uma coisa e as séries, outra: o aviso conta o motivo, e você
completa. A frase do exame anterior cita só o que está **neste Mac**: sem nenhum, ela diz que as imagens não
estão disponíveis. Se há um mais recente no PACS, o aviso de N T e o painel dão a data dele, e U o traz.

**Exame anterior no PACS.** O NeuroLaudo pergunta aos servidores da lista do IsiX (Passo 2) pelos exames do
paciente: sozinho, quando o exame acabou de vir do PACS; nos outros casos, só quando você aperta U. Nada é
trazido sem U, a não ser que você ligue a opção no painel. Um exame só conta como do mesmo paciente se tiver
o mesmo número e também a mesma data de nascimento ou o mesmo nome, porque clínicas diferentes podem dar o
mesmo número a pessoas diferentes. Quando o nome do exame serve para vários níveis (na tabela TUSS, "RM -
Coluna cervical ou dorsal ou lombar"), o nível vem do nome das séries.

### Exame que chega pela rede

O exame do botão do PACS abre na primeira série que chega. Quando chega a última imagem, o NeuroLaudo abre as
outras séries e arruma as janelas. Se você já começou a ler (rolou a série ou usou uma tecla), ele não mexe em
nada: avisa que o exame está completo, e **K** abre o resto. Um exame que o PACS envia por conta própria só abre
sozinho se não houver nenhum outro na tela.

## Passo 8 — Volumetria cerebral (opcional, uso em pesquisa)

A volumetria mede hipocampos, amígdalas, tálamos, ventrículos laterais, córtex,
substância branca e encéfalo em um T1 volumétrico e compara cada volume com o de
adultos saudáveis da mesma idade e sexo. **Não é validada para diagnóstico**: é
apoio, como o restante do NeuroLaudo. Os detalhes e o que já foi conferido
estão em `docs/VOLUMETRIA.md`.

**Só em Mac com chip Apple.** Em Mac com chip Intel, o motor (volumetria e lesões no
FLAIR) não instala; as medidas, o ASPECTS e o texto para o laudo não dependem dele.

**Instalar o motor (uma vez).** É um programa à parte, de cerca de 2,5 GB (com a
medida das lesões no FLAIR, abaixo), que fica em uma pasta só e não exige Xcode. Cole no Terminal e aguarde (em um Mac limpo, com
internet rápida, levou 2 minutos; o IsiX pode ficar aberto):

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/mateusbarbqueiroz-max/neurolaudo/main/mac/instalar-volumetria.sh)
```

No fim deve aparecer "Pronto. O motor de volumetria está em: …". Para remover,
basta apagar essa pasta.

**Usar.**

1. Abra no IsiX a série **T1 volumétrica (3D) sem contraste** do exame.
2. Menu **Plug-ins > Filtros de imagem > Volumetria cerebral (pesquisa)…**.
3. Aguarde alguns minutos (em servidor de teste levou de um minuto e meio a
   dois e meio; no seu Mac ainda não foi medido). O IsiX continua utilizável
   enquanto isso.
4. Ao terminar, aparece uma janela com o nome do paciente e a frase (o botão
   **Copiar** leva só a frase), e o exame ganha duas séries novas:
   - **NeuroLaudo: volumetria (pesquisa)**: o relatório, com a tabela, os
     percentis e os gráficos, e uma página de conferência;
   - **NeuroLaudo: mapa da segmentação (pesquisa)**: o T1 com as estruturas
     coloridas, corte a corte, que abre sozinho ao lado, no mesmo corte em que
     o T1 está (veja `docs/volumetria-no-isix.png`). Se você já estiver em outro
     exame, ele não abre por cima: volte ao exame para conferir.
5. **Confira o mapa antes de usar os números**: cada estrutura no lugar e do
   lado certo. Hipocampo, amígdala e tálamo têm uma cor para cada lado
   justamente para que uma troca de lado apareça.
6. Percentil de estrutura pequena perto do limite (por exemplo, hipocampo no
   percentil 4 ou 6) deve ser lido como limítrofe: o método tem um ruído de
   1 a 3 % nessas estruturas.

7. **Comparação com o exame anterior.** Se o mesmo paciente já teve a
   volumetria feita **neste Mac** em um exame mais antigo, o relatório ganha uma
   página a mais: o volume de cada estrutura nos dois exames, a variação, a taxa
   por ano e quanto a medida varia só por repetir o exame. Só sai marcado o que
   passou desse limite. Para comparar com um exame antigo que ainda não foi
   medido, rode a volumetria primeiro no T1 do exame antigo e depois no atual.
   Para isso o NeuroLaudo guarda no Mac um histórico com volumes, datas, idade
   e sexo; nome, número do paciente e do exame não ficam escritos (viram um
   código que só este Mac reconhece). Para apagar o histórico, apague a pasta
   `~/Library/Application Support/NeuroLaudo/historico`.

O comando recusa séries que não servem (TC, série com poucos cortes, FLAIR,
difusão) e avisa quando o nome da série sugere contraste. A imagem não sai do
Mac: o motor roda nele, e os arquivos temporários são apagados no fim.

## Passo 9 — Lesões no FLAIR (opcional, uso em pesquisa)

Mede o volume total das lesões de substância branca no FLAIR com o WMH-SynthSeg
(FreeSurfer 8.2), como o LesionQuant. Vem com o motor do Passo 8. **Não é validada
para diagnóstico**; o estudo que levou a ela está em `docs/LESOES-FLAIR.md`.

1. Abra no IsiX a série **FLAIR** do exame (de preferência 3D, de cerca de 1 mm).
2. Menu **Plug-ins > Filtros de imagem > Lesões no FLAIR (pesquisa)…**.
3. Aguarde alguns minutos (no servidor de teste, 5 minutos e cerca de 6 GB de
   memória; no seu Mac ainda não foi medido). Uma análise por vez: volumetria
   ou lesões.
4. O exame ganha duas séries: **NeuroLaudo: lesões no FLAIR (pesquisa)** (o
   relatório) e **NeuroLaudo: mapa das lesões (pesquisa)** (o FLAIR com as
   lesões em vermelho, que abre ao lado). **Confira o mapa corte a corte**.
5. A frase vai para o **Texto para o laudo**, no formato da clínica escolhida.

Como ler o número:

- **É uma estimativa.** Contra a marcação de especialistas em 110 exames públicos,
  metade dos volumes errou menos de 2,8 mL. Com muita lesão (acima de 15 mL), o
  método costuma marcar a menos, às vezes muito; o relatório avisa a partir de 10 mL.
- **Saudáveis de 19 a 50 anos:** mediana de 0,6 mL, 95 % até 3,3 mL. Não há
  referência por idade.
- **Comparação com o exame anterior** (do mesmo paciente, medido neste Mac): só por
  repetir o exame, o volume pode mudar até 40 % na mesma aquisição (ou 0,5 mL, se for
  mais) e até 80 % quando ela muda (ou 1 mL). Uma lesão nova pequena pode ficar dentro
  dessa variação: o volume total não substitui a comparação lesão a lesão.
- Nada disso foi conferido em esclerose múltipla.

## Opcional — trazer exames antigos

No IsiX: **Arquivo > Importar > Importar estudos do Horos ou OsiriX…**. Ele copia os
estudos para o banco dele e não mexe no banco do OsiriX.

## Lembrete

O IsiX não declara certificação para diagnóstico. Para laudo diagnóstico, o
OsiriX MD continua sendo o seu visualizador certificado.
