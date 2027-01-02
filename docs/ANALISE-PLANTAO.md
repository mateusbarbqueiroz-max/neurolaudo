# Análise: laudar 60 exames por dia com o IsiX e o NeuroLaudo

28 e 29/12/2026. O Claude usou o IsiX 6.2.2, em português, em um servidor Mac, como quem lauda 60 exames por dia: abrir,
ler, comparar com o anterior, medir, copiar para o laudo e passar ao próximo. Os exames são sintéticos (nenhum paciente),
e um editor de texto fez o papel do Laudite. As teclas estão em `docs/ATALHOS.md` e na folha `docs/atalhos.pdf`; o modo de
usar, em `docs/GUIA-INSTALACAO.md`, Passo 7.

Com 60 exames por dia, 10 segundos perdidos em cada um são 10 minutos no fim do dia. Foi esse o critério: primeiro o que
se repete em todo exame, depois o que pode levar a erro.

## O que atrapalhava e o que mudou

### Abrir

| O que vi | O que mudou |
| --- | --- |
| O IsiX abre só a primeira série, em TC quase sempre o localizador | O exame se arruma sozinho conforme a região, com cada sequência sempre no mesmo lugar. **N O** guarda a sua arrumação |
| Arrumar levava 9 s na RM de encéfalo de teste, por causa da animação das janelas | 3 s no mesmo exame |
| O exame que chega devagar do PACS ficava com uma série só | Ele se arruma quando a transferência termina, sem mexer nas janelas se você já estiver lendo |
| Um exame que chegava podia abrir por cima do que se lia | Só abre sozinho com a tela vazia |
| Com um aviso do próprio IsiX na tela (ele diz quantos exames antigos apagou), o exame que chegava ficava com as séries uma sobre a outra | O exame espera você clicar em **OK** e então abre arrumado. Até lá, o NeuroLaudo escreve embaixo na tela que o exame está esperando: o aviso do IsiX pode estar atrás do navegador |
| Esperar cada exame vir do PACS | O próprio IsiX pode buscar os exames do dia e os anteriores antes de você precisar (guia, "Exames do dia já no Mac"). O NeuroLaudo passou a conviver com isso: o que chega fica na lista |

### Ler e comparar

| O que vi | O que mudou |
| --- | --- |
| Achar o anterior, pôr ao lado, alinhar corte, zoom e janela tomava vários cliques | **U** faz tudo de uma vez; **U** de novo volta |
| Se o anterior só estava no PACS, era preciso buscá-lo no sistema do hospital | **U** o traz do PACS. Uma opção do painel (desligada de fábrica) o traz sozinha |
| Podia servir de anterior um exame de outra parte do corpo (tórax para crânio, cervical para lombar) | Só vale a mesma parte do corpo, em outro dia, do mesmo paciente (número **e** nascimento ou nome) |
| Nomes de tabela ("RM - Coluna cervical ou dorsal ou lombar") não dizem qual foi feito | A região vem do nome das séries |
| O botão do PACS fecha o exame que se lia para abrir o antigo | Os dois ficam lado a lado |
| O painel fixo cobria parte das imagens | As imagens ficam ao lado dele |
| Na lombar, com cada bloco do axial no plano do seu disco, o T1 ficava parado quando o T2 passava ao disco seguinte | As séries rolam juntas pela coluna toda |
| Na mesma lombar, trocar o T2 pelo T1 em uma janela mudava de disco. Um axial aberto na janela de um sagital começava do primeiro corte, e os outros iam junto | A série que entra abre onde se estava naquele plano |
| Ao voltar com ⌘← às séries de antes, todas recomeçavam do primeiro corte, que no sagital é só ar | Cada uma volta ao corte em que estava |
| O exame anterior, com os blocos em outra inclinação, entrava até um corte fora e se desencontrava ao rolar | **U** o põe no mesmo lugar do mesmo disco, e ele segue assim pela coluna toda |
| No MPR, **U** comparava o corte em que a série estava, e não o ponto que se olhava; na volta, o MPR ficava escondido atrás das séries | **U** parte do ponto da cruz, e **U** de novo volta ao MPR (02/01/2027) |
| Com a cabeça em outra posição no exame anterior, nenhum corte de um é igual ao do outro. No MPR, era refazer os planos à mão nos dois | No crânio, **U** abre ao lado o MPR do anterior, no mesmo ponto e na mesma inclinação, e um acompanha o outro (02/01/2027) |
| Ver nos três planos algo achado em um FLAIR de 5 mm pedia achar o T1 3D, abrir o MPR e levar a cruz até o mesmo ponto | **Y** com o ponteiro em cima faz tudo; **Y** de novo volta às séries, no ponto da cruz (02/01/2027) |
| Dentro do MPR, toda letra pedia **⌃⌥** | Valem as mesmas letras das séries (02/01/2027) |
| O painel fixo cobria a borda do MPR, e abri-lo escondia o MPR atrás das séries | O MPR fica na frente, ao lado dele (02/01/2027) |
| Trocada a sequência com o MPR aberto, ele ficava na tela depois de o exame concluído, e o paciente seguinte abria ao lado do MPR do anterior | Ele fecha com o exame, ou antes, quando as séries o cobrem (02/01/2027) |
| Saber em que nível está um corte axial pedia voltar ao sagital e contar | **N R** escreve o nível no alto de cada corte |

### Medir

| O que vi | O que mudou |
| --- | --- |
| Era preciso achar o comando certo em três níveis de menu | **G** reconhece o que foi desenhado e copia a medida. Com os dois exames na tela, escreve hoje e antes |
| Ângulo caloso e Cobb eram lidos na tela e ditados | **G** lê as ferramentas de ângulo do IsiX, também no MPR, e escreve a frase |
| O segundo eixo desenhado depois do primeiro **G** virava "Lesão 2", e a medida apagada e refeita ficava duas vezes no texto | **G** de novo completa ou troca a medida da mesma lesão |
| O resultado abria uma janela que pedia clique | Um aviso que some sozinho, com o texto já copiado |
| Escalas visuais e ASPECTS só com o mouse | Pelo teclado, e cada nota entra no texto na hora |

### Laudar e passar ao próximo

| O que vi | O que mudou |
| --- | --- |
| Técnica e exame anterior eram digitados | **N T** copia os dois, lidos do cabeçalho das imagens, no formato do DF Star ou do Sabin |
| Nada avisava de série não vista | **N X** avisa uma vez; a segunda conclui |
| Fechar tudo, voltar ao Laudite e achar o próximo eram passos separados | **N X** copia o texto, fecha, marca "ditado" na lista e volta ao Laudite |
| Na lista, a linha de baixo era o exame antigo do mesmo paciente, ou um já ditado | **N X** deixa marcado o próximo por laudar; **Enter** abre, ou **⌃⌥P** em qualquer janela do IsiX. **N P** pula um exame que vai esperar |
| Concluir fechava também o outro exame do mesmo dia | O outro exame do dia fica na tela, já arrumado |
| Fechar o exame errado obrigava a procurá-lo na lista | **N Z** traz de volta o último, no mesmo corte |
| Cada tecla pedia um clique na imagem e outro para voltar ao Laudite | Com uma opção do painel, **⌃⌥ e a letra** valem com o cursor no Laudite. Vem desligada: a tecla pode já ser de outro programa |

### O que podia levar a erro

- A volumetria que terminava com outro paciente na tela abria sem dizer de quem era. Agora diz o nome e não abre por cima.
- O painel das escalas e o do ASPECTS ficavam abertos por cima do paciente seguinte. Agora fecham junto com o exame.
- Um exame fechado com linhas desenhadas voltava sozinho para a tela 10 segundos depois. Corrigido.
- Com a busca automática do IsiX, o NeuroLaudo abria sozinho o exame antigo, que chega por último. Agora não abre nenhum.
- O mesmo número de paciente em duas clínicas misturava pacientes. Agora o nascimento ou o nome também precisa bater.

**Em uma revisão do programa inteiro (31/12 e 01/01), achei mais estes, que já estavam em versões publicadas. Todos corrigidos:**

- **Nome das séries.** O IsiX entrega ao complemento o nome do protocolo do aparelho, e não o da série. Em muitos exames reais todas têm
  o mesmo nome ("BRAIN WO/W"), e disso dependem **K**, **U**, a técnica (com ou sem contraste) e a unidade do ADC. Os exames sintéticos
  não mostravam isso. Agora o nome vem do arquivo.
- **Exame errado.** Depois de **U**, com a janela do exame antigo na frente e a de hoje fechada, **N X** podia concluir o antigo, e
  **N T** copiar a técnica dele. Um segundo **N X**, apertado antes de ver o resultado do primeiro, podia concluir outro paciente. Um
  exame que acabava de chegar podia abrir por cima de outro paciente, e um já concluído podia voltar à tela.
- **Medidas.** O Cobb acima de 90° saía como o suplementar. Uma linha longe da lesão virava o terceiro diâmetro. Com três janelas
  abertas, o hematoma podia usar a linha de outra lesão. O ASPECTS saía "à direita" se o lado não fosse escolhido. Agora nenhuma linha
  entra ou fica de fora calada, e o que está em dúvida é dito.
- **Coluna.** Com o sacro inclinado, o nome do disco podia sair trocado (**N R**). Com a coluna em duas janelas, a letra C numa delas
  trocava os nomes da outra. **U** entre um axial reto e um em blocos ficava até 15 mm fora dizendo "no mesmo nível".
- **Privacidade.** Se **N P** achava um exame sem imagens, o nome do paciente ia para o arquivo de registro do complemento, no próprio Mac.
  Agora o nome só aparece na tela.

## Recursos do próprio IsiX que valem a pena

- **Visualizador 2D > Área da tela > Dois terços à esquerda** deixa as imagens de um lado e o Laudite do outro.
- **Option e a roda do mouse** sobre uma série fina engrossam o corte em MIP. Para SWI, escolha MinIP em **Slab espesso**.
- As séries do mesmo exame rolam juntas pela posição, sem ligar nada.
- **A roda do mouse** passa os cortes da imagem sob o ponteiro com o cursor no Laudite: dá para rolar ditando.
- **Rede > Janela de consulta/recuperação automática…** traz os exames do dia e os anteriores sem você pedir.
- **Hoje CT** e **Hoje MR**, na coluna da esquerda da lista, mostram só os exames do dia.
- **Limpeza automática**: de fábrica ela nunca apaga um exame com medida, e o disco enche. O guia diz as quatro opções a mudar ("Para o
  disco não encher").
- Para quem usa as teclas, as imagens podem ficar 15 % mais altas: com um exame na tela, desmarque **Janela > Mostrar barra de
  ferramentas do viewer 2D** e marque **Janela > Ocultar títulos no mosaico**. Vale até fechar o IsiX; os exames seguintes abrem assim.

## Tempos medidos

No servidor com Apple Silicon, em exames pequenos: 2 a 4,5 s para o exame abrir arrumado, 1 a 2 s para o anterior entrar ao
lado, menos de 1 s para concluir. Em um Mac Intel virtual, uns quatro vezes mais lento, com exames de tamanho real:

| Exame | Primeira imagem | Todas as séries |
| --- | --- | --- |
| RM de encéfalo, 772 imagens de 512 x 512, 7 séries | 3 s | 16 a 25 s |
| Angio-TC de 0,6 mm, 598 cortes, 2 séries | 2 a 2,5 s | 5,5 a 8 s |

Um exame pequeno leva quase o mesmo tempo nesse Mac: o que demora é o IsiX montar cada janela, não ler as imagens.

Em um servidor com chip da Apple (M1 virtual, 3 núcleos, 7 GB; 01/01/2027):

| Exame | Primeira imagem | Todas as séries |
| --- | --- | --- |
| RM de encéfalo, 772 imagens de 512 x 512, 7 séries | 1 s | 5,5 s |
| Angio-TC, 1833 imagens, 2 séries na tela | 1 s | 2 s |
| RM de encéfalo pequena, 420 imagens, 7 séries | 0,8 s | 5 a 6 s |
| Botão do PACS com o IsiX fechado, exame ainda no PACS (de teste) | 9 s | 6 s depois de acabar de chegar |
| O mesmo, com o exame já no Mac | 5 s | 9 s |

Depois da primeira imagem, o tempo é o do IsiX criando uma janela por série, uns 0,8 s cada. Procurei um ajuste que o encurtasse: com menos
botões na barra de ferramentas, sem o do NeuroLaudo ou com a barra dentro de cada janela, o tempo foi o mesmo; com a barra escondida,
cerca de 1 s a menos em 10. Em uma tela Retina, este Mac virtual leva o dobro: 10 a 13 s para as 7 janelas. No seu, só medindo lá. O que
pesa é do próprio IsiX, e só o autor dele pode mudar: a barra que cada janela monta e a lista de séries, que é refeita em todas as janelas a
cada uma que abre (`docs/FATOS-ISIX.md`).

## Conferência com exames reais (31/12/2026)

O uso acima foi com exames sintéticos. Depois, conferi as contas do NeuroLaudo em exames de verdade, anonimizados, de um acervo
público (Imaging Data Commons, do instituto de câncer dos EUA). Por isso há muito tumor e pouco AVC, e os aparelhos são de lá.
Nesta tabela foram só as contas do programa, fora do IsiX (o uso dentro dele vem depois); nenhuma imagem desses exames está no
repositório.

| O que | Exames reais | Antes | Agora |
| --- | --- | --- | --- |
| Reconhecer as séries pelo nome | 467 exames de RM e TC de neuro | em 72, a arrumação ao abrir podia ser melhor (série não reconhecida ou trocada) | corrigida; os nomes que mudaram foram revistos um a um |
| **U**, encéfalo, axial, RM | 43 pares do mesmo paciente | 41 a até 5 mm do corte certo, 2 a até 10 mm | igual |
| **U**, TC de crânio com outra inclinação (gantry, ou a cabeça mais fletida) | 17 TC, com 8 controles simulados de cada uma: a mesma cabeça, girada e deslocada por mim | 88 % a até 5 mm; com mais de 10° entre os cortes, 11 de 47 falhavam (até 27 mm fora, ou sem resposta) | 99 % a até 5 mm, no máximo 9 mm; a partir de 10°, o aviso diz que a inclinação é outra |
| **U**, encéfalo, coronal e sagital, RM | 1 paciente da GE com 6 exames em todas as combinações (90 pares) | não medido | coronal: 24 de 30 a até 5 mm do corte certo, no máximo 8; sagital: 54 de 60 a até 3 mm, e nos outros 6, sem resposta pela imagem, o aviso diz "aproximado". Com "no mesmo nível", no máximo 8 mm fora |
| **U**, blocos finos (ouvidos, até 6 cm de altura) | 11 pares do mesmo paciente | 3 ficavam 13 a 23 mm fora, e o aviso dizia "no mesmo nível" | 10 a até 5 mm e 1 "aproximado"; "no mesmo nível" em 9, todos certos |
| **U**, um bloco fino e a cabeça inteira | 172 blocos recortados de exames reais | 23 % a mais de 10 mm, até 11 cm | 3,5 % a mais de 10 mm; "no mesmo nível" em 145, dos quais 6 a mais de 8 mm |
| **U** no MPR, encéfalo: o encaixe das duas cabeças | 99 pares de RM do mesmo paciente (T1 3D de voluntários, glioblastoma antes e depois da cirurgia, T2 de schwannoma vestibular, angio-RM), 6 pares de TC de crânio (5 em cortes de 5 mm) | não existia | RM: 93 com o MPR lado a lado, todos certos; em 6 entram as séries, com o aviso (4 encaixes errados, 1 sem resposta e 1 certo, mas duvidoso). Diferença para outro programa de alinhamento, no pior ponto da cabeça: mediana de 0,6 mm. TC: 5 certos, a até 2,8 mm no pior ponto, e 1 recusado. Até a correção de 02/01/2027, um deles passava com 5 mm de erro: alguns tomógrafos preenchem com −2048 o que fica fora do círculo da imagem, e a borda desse círculo, que não anda com a cabeça, prendia o encaixe |
| **U** no MPR, T1 3D com contraste em um exame e sem ele no outro (02/01/2027) | 75 pares do mesmo paciente: 48 de glioblastoma, 27 de antes, durante e depois da cirurgia (8 deles com um T1 de outro tipo, MP2RAGE) | entravam as séries | 42 com o MPR lado a lado, todos certos: no pior ponto da cabeça, no máximo 3,4 mm de diferença para o outro programa (em um par quem errava era ele, conferido por um terceiro exame). Nos outros 33 ficam as séries, com o aviso; estão ali todos os encaixes errados. O limite é próprio, 0,55: com 0,5 entraria um par 5 mm fora. Entre o FLAIR 3D e o T2 3D quase nada se confirma (1 de 14): ali não se tenta |
| **U** no MPR, TC de crânio com outro filtro, ou com contraste em um só | 4 TC com partes moles e osso, uma delas também sem e com contraste, giradas por mim de três jeitos | entravam as séries | outro filtro: até 0,4 mm; contraste: 1,3 mm no pior ponto |
| **U** no MPR, fora do encéfalo | 12 TC de pescoço e tronco | não existia | nenhum encaixe aceito: ali são sempre as séries |
| **U**, coluna, RM | 7 pacientes com mais de um exame, em todas as combinações | na torácica, 15 de 29 comparações a mais de 12 mm, até 12 cm fora; no resto da coluna, 1 de 23 | de 78 comparações, "no mesmo nível" em 45, todas certas (eram 44 até 01/01/2027: em um campo grande, o ruído do ar atrapalhava a conta); nas outras, "aproximado" |
| **U**, coluna, TC (reformatada por mim de TC de tórax e abdome) | 17 pares do mesmo paciente | com um bloco de 10 cm, 5 em outra vértebra | altura certa nos 17; "no mesmo nível" em 10, "aproximado" em 7 |
| Coluna: a série adquirida, e não o 3D nem a reformatação dele | 467 exames e 91 pares com o anterior | em 4 exames (3 cervicais ou torácicos e uma lombar), abria o 3D ou a reformatação no lugar do T2 adquirido; em 1 par, **U** punha a reformatação ao lado do T2 | corrigido |
| **N R**, nome dos discos, com cliques simulados em qualquer ponto do disco | 868 colunas lombares, 766 torácicas e 27 cervicais, de TC, com as vértebras já marcadas por outros | lombar: nome trocado em 8 pacientes; torácica: em 9 | nenhum nome trocado |
| **N R**, nome escrito no corte axial | 797 colunas lombares | L5-S1 inclinado sem nome em 14 % dos cortes; com um só disco marcado, um em cada doze cortes retos com o nome vizinho | 1,5 % sem nome; um em cada setenta. Marque ao menos três discos |
| **N R**, disco esquecido entre os marcados | cerca de 1.500 colunas | não avisava em gente pequena | avisa em 99,9 %, e sem motivo em 0,5 % |
| Séries com a primeira imagem em outro plano (reformatações da GE, de RM e de TC) | 8 de 182 séries em exames inteiros | **U** podia mostrar essa imagem no lugar do corte, na coluna em todos os níveis; a sagital não abria na linha média; a volumetria recusava a série | ela não conta como corte |
| Técnica: campo magnético | 360 RM | 318 certos; nos outros 42 o exame não informa | igual |
| Técnica: contraste | 360 RM e 233 TC | em 33 RM e 38 TC, a frase estava errada ou sem base | corrigida (36) ou "___" com aviso, quando o nome do exame e as séries se contradizem (35) |
| ADC: unidade do aparelho | 108 mapas, 32 modelos de aparelho | certa no encéfalo; fora dele, 6 de 1.105 cortes sairiam dez vezes maiores | certa em 106 mapas, 2 não reconhecidos, nenhum errado |
| Lado contralateral, com áreas simuladas a 10, 15 e 20 mm da linha média | 515 cortes de RM, ADC e TC | a segunda área era reconhecida em 77 a 98 % | 95 a 100 % |

Para o nível da coluna, também comparei exames de pacientes diferentes, em que o programa nunca deveria dizer "no mesmo nível": em RM,
não disse em nenhuma de 465 comparações; em TC, em uma de 272. São poucos pacientes: na torácica, continue conferindo.

### Dentro do IsiX, com exames reais (01/01/2027)

Os mesmos exames públicos, agora usados no IsiX do servidor Mac pelo teclado: 22 exames de 5 fabricantes (GE, Philips, Siemens, Hitachi e
Toshiba), sendo 7 RM de encéfalo, 4 TC de crânio, 10 RM de coluna e 1 RM de cabeça e pescoço. Só li textos: nomes das janelas, cortes e o que
foi copiado. Nenhuma tela foi guardada.

| O que | Resultado |
| --- | --- |
| Abrir e arrumar | 1 a 7 janelas em 11 a 35 s (Mac Intel virtual, umas quatro vezes mais lento que o seu). Antes do conserto dos nomes, uma RM de encéfalo da Philips abria uma janela só |
| Técnica (**N T**) | certa nos 20 exames em que pedi, comparada com o campo e o contraste do cabeçalho de cada série; uma TC de crânio com contraste, que antes saía "sem", agora sai "antes e após" |
| Exame anterior (**U**), 5 pares | a mesma sequência ao lado, também entre fabricantes diferentes. Encéfalo: 1 a 2 mm do nível. Coluna, pelos sagitais: 2 cervicais, 1 torácica e 1 lombar, todas com resposta pela imagem. **U** de novo devolveu as janelas iguais nas 5 |
| Onde cada série começa | em uma cervical da Siemens, os sagitais abriam todos no corte 16 de 18, quase fora do canal, porque o IsiX os punha na altura da primeira imagem do localizador. Corrigido: nos 11 exames com sagital, todos abrem na linha média |
| Memória do IsiX | 0,2 a 1,3 GB |

Um dos exames tem o nome trocado na origem ("MRI_brain", com todas as séries da torácica). O NeuroLaudo acredita no nome do exame: ele abriu
com a arrumação do encéfalo, e o resto só veio com **K**.

Limites que ficaram:

- Na torácica o aviso "aproximado" é comum: as vértebras se parecem. Conte pelo sagital.
- O IsiX pede as imagens ao PACS sem compressão. Se vierem comprimidas mesmo assim, o NeuroLaudo lê as que estão em JPEG sem perda, a
  forma mais comum (1.234 arquivos feitos por dois programas independentes, todos iguais ponto a ponto), e em JPEG 2000, com o leitor
  do macOS. Ele reduz a imagem a 256 tons, o que basta: nos 78 pares de coluna, 44 certos em vez de 45, com até 0,1 mm de diferença, e
  nenhum falso em 465 pares de pacientes diferentes (conferido também dentro do IsiX, com um exame de teste). Em JPEG-LS, e na TC de
  16 bits em JPEG 2000, não: o nível sai sempre "aproximado" (em 40 pares reais, até 12 mm fora em 33, no máximo 23 mm).
- Se os dois blocos finos foram feitos em alturas diferentes (um nas órbitas e outro nos ouvidos), o nível pode sair até 2 cm fora,
  quase sempre com o aviso "aproximado" (em 172 pares assim, 12 saíram como "no mesmo nível", e 5 deles estavam mais de 8 mm fora): role
  e use **Sincronizar**. Sela e mastoides usam a mesma conta, mas não achei pares públicos para medir.
- Com inclinações diferentes, os dois cortes só coincidem no meio da imagem: a 8 cm dele, 10° são 14 mm. Com cortes finos nos dois exames,
  compare no MPR (**Y**): ali os planos do anterior acompanham a inclinação. Entre séries de 5 mm, isso não tem conserto.
- No MPR dos dois exames, o encaixe é o do crânio inteiro. Depois de uma cirurgia, ou com efeito de massa, o osso coincide, e o que saiu do
  lugar aparece deslocado: é o que se quer ver. De TC de crânio do mesmo paciente só achei 6 pares; confira o primeiro caso de TC.
  Dentro do IsiX, a TC foi vista com exames sintéticos: **Y** sobre o corte de 5 mm abre o MPR da série de 1 mm, e **U** põe o do controle ao
  lado, também com o gantry inclinado em um exame ou nos dois.
- Uma escoliose que mudou entre os exames não se corrige com um deslocamento só: o nível fica certo, e o lado, até 15 mm fora.
- Com os ombros cortados pelo campo, no fim do pescoço, a segunda área pode não ser reconhecida como contralateral.
- Se nem o nome nem o cabeçalho falam em contraste, a técnica diz "sem". Confira.

## Com mais de um monitor (01/01/2027)

Os servidores Mac só têm uma tela; liguei outras, virtuais, e li exames sintéticos com dois e com três monitores, com o IsiX como
vem de fábrica (a lista em um monitor, as imagens nos outros) e com imagens em todos. O que estava errado e foi corrigido:

- com imagens em dois monitores, o exame abria com uma série em cada um, e o NeuroLaudo o deixava assim, sem arrumar;
- **U** empurrava as outras séries de um monitor para o outro e podia deixar um deles vazio. Agora os dois exames ficam lado a lado no
  monitor em que você lia, e o outro não muda. Com monitores em pé, um exame em cada ou, se só um tem imagens, um em cima do
  outro;
- 1 a 2 segundos depois de abrir o exame ou de apertar U, a série ativa mudava sozinha para a última do outro monitor, e a tecla
  seguinte valia para ela. Agora a série que você lia continua ativa;
- com o Laudite na frente, **também com um monitor só**, sair da comparação deixava valendo outra série: o U seguinte respondia que
  o exame anterior não tinha série equivalente. Corrigido;
- **N Z** trazia de volta até a série que você tinha fechado segundos antes de concluir, e a deixava ativa. Agora volta só o que
  estava na tela.

Abrir, comparar, concluir, trazer de volta, guardar a arrumação (N O) e as teclas ⌃⌥ com um editor de texto na frente passaram nas duas
configurações. A comparação com dois monitores passou a fazer parte do teste automático de toda segunda-feira.

**O laudo e a lista em um monitor, as imagens no outro** (02/01/2027, depois que você disse que lauda com dois monitores). Com um editor de
texto no lugar do Laudite:

- a cada exame que chegava e a cada clique em uma imagem, a lista de exames do IsiX cobria o laudo inteiro, e era preciso clicar no laudo de
  novo. Agora o laudo continua à vista, e também o que estiver ao lado dele, como a página do PACS;
- a lista aparece quando você a chama (o ícone do IsiX no Dock ou o botão **Banco de dados** da barra das imagens; com ⇧, ele não as fecha)
  ou quando fecha a última imagem, e sai da frente quando um exame abre;
- os avisos, as escalas, o ASPECTS e o painel de teclas saíam por cima do laudo. Agora saem no monitor das imagens;
- um painel que você arrastava para o segundo monitor voltava para o do laudo depois de fechar o IsiX. Agora abre onde você o deixou;
- com o laudo **em tela cheia** e nenhuma imagem aberta, o macOS trocava a tela cheia pela lista a cada exame que chegava. Agora a tela cheia
  fica, e a lista só aparece quando você a chama, pelo Dock ou por ⌘Tab.

Conferi com exame aberto pelo link, pela lista e vindo de um PACS de teste, e com a busca no PACS aberta atrás do laudo. Também li três
exames seguidos só com as teclas ⌃⌥, e o laudo não saiu da vista em nenhum passo. O principal entrou no teste automático. Com a lista no
monitor das imagens e só o laudo no outro, também funciona, com o laudo em janela ou em tela cheia.

**Imagens nos dois monitores, e o laudo por cima das de um deles:**

- um clique em uma imagem agora só muda o monitor em que foi dado. Com um monitor só, nada mudou: o clique traz o IsiX inteiro para a
  frente;
- se a série que você lia estava embaixo do laudo, **U** punha os dois exames ali embaixo, fora da vista. Agora eles vão para o outro
  monitor;
- depois de **U** em uma série e, com o laudo em tela cheia, em outra, um clique na primeira não a deixava ativa, e as teclas continuavam
  valendo para a segunda. Agora o clique vale.

**Duas coisas que apareceram nesse teste e valem para qualquer Mac** (02/01/2027):

- um exame aberto de novo logo depois de concluído começava por outra série, e não pela primeira da sua ordem: **U** e **K** passavam a valer
  para ela. Era a miniatura que o IsiX deixa selecionada na lista quando o exame fecha. Agora ele começa como da primeira vez, a não ser que
  você escolha uma série clicando nela na lista;
- **U** em uma série que o exame anterior não tem só dizia que não havia equivalente. Agora entra a mais parecida do mesmo plano, e o aviso
  diz o que faltou.

## Em tela Retina, como a do MacBook (01/01/2027)

Todas as telas do teste eram comuns. Liguei uma Retina virtual, do tamanho da de um MacBook Pro de 14 polegadas, também como a única tela do
Mac, e refiz nela a abertura do exame, os níveis da coluna (com os cliques na série e no MPR), a medida com duas linhas, a comparação e o
painel. Saiu tudo no lugar, no tamanho e com o valor certos, menos duas coisas, já corrigidas:

- no MPR, **com o Laudite na frente**, os nomes dos discos encolhiam à metade assim que você rolava a imagem;
- **U** com um exame em uma tela comum e o outro em uma Retina: um saía com o dobro do tamanho do outro.

O teste automático de toda segunda-feira passou a conferir os nomes dos discos no MPR em uma tela Retina.

## O que só dá para conferir no seu Mac

Os exames e o PACS do hospital, o próprio Laudite, o OsiriX MD de verdade no mesmo Mac, os seus monitores (os do teste eram virtuais) e os
tempos no seu Mac.

## Ligação com o PACS do hospital

É o que mais atrapalha hoje: o OsiriX do seu Mac busca e o IsiX não. `mac/conferir-pacs.sh` (guia, Passo 2) compara os dois
e testa cada servidor com um comando só; com a palavra `copiar`, deixa o IsiX igual ao OsiriX. Conferi com um PACS de teste.

## Ideias que ficaram para você escolher

Já prontas, todas pela tecla G (guia, Passo 7, "As medidas"): os **ângulos** caloso e de Cobb (29/12), a **descida das
tonsilas** em relação à linha de McRae e a **densidade ou o ADC** de uma área, com o lado contralateral (30/12). E, pela
tecla **N R**, o **nível da coluna** escrito em cada corte axial, a partir de um clique em cada disco do sagital (30/12).

Da lista original não falta nenhuma. Uma que nasceu do uso: com **um clique só**, no L5-S1 ou no C2-C3, o NeuroLaudo achar os
outros discos na imagem, para você conferir. Medi um método simples em 219 séries sagitais reais de lombar (108 pacientes, banco público
SPIDER): em 8 delas (5 pacientes) o nome de algum disco sairia trocado. É erro demais para um laudo, e por isso não entrou. Um método
melhor (uma rede treinada) é possível, mas poupa uns quatro cliques por exame de coluna: só vale se você sentir falta.
