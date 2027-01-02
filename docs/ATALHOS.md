# Teclas do NeuroLaudo

Para imprimir, uma página: [`atalhos.pdf`](atalhos.pdf) (feita de `atalhos.html`).

A mesma letra funciona de quatro jeitos:

- sobre a imagem, **N** e depois a letra (N sozinho mostra a lista na tela por cinco segundos);
- em qualquer janela do IsiX, inclusive o MPR 3D e a lista de exames, **⌃⌥** (Control e Option) e a letra;
- por clique, no painel fixo (**N N**);
- com o cursor no Laudite, sem clicar na imagem: também **⌃⌥** e a letra, depois de ligar a opção **Teclas ⌃⌥ também com o
  Laudite na frente** no painel. Vem desligada, porque uma dessas teclas pode já ser de outro programa.

Sete letras dispensam o N sobre a imagem e dentro do MPR: **G F K U Y J** e o próprio **N**. Se você der uma delas a uma ferramenta nas
preferências do IsiX, vale a sua escolha, e o comando continua no N e no ⌃⌥.

## Em todo exame

| Tecla | O que faz |
| --- | --- |
| **N T** | Copia a linha da técnica e a do exame anterior, no formato da clínica. |
| **U** | Exame anterior ao lado, na mesma sequência, no mesmo corte e no mesmo zoom, rolando junto. ⌘→ e ⌘← trocam a sequência nos dois. U de novo volta às janelas de antes. No MPR, parte do ponto em que a cruz está; no crânio, com cortes finos nos dois exames, entra ao lado o MPR do anterior, alinhado, e um acompanha o outro. Se o anterior não tem a sequência, entra a mais parecida, e o aviso diz qual. Na coluna, o nível vem do sagital; com dúvida, o aviso diz "aproximado". Se o anterior só está no PACS, U o traz, e ele entra ao lado quando chega; o que vem pelo botão do PACS também entra sozinho. |
| **Y** | MPR com a cruz no ponto em que está o ponteiro. Em uma série de cortes grossos, abre o do T1 3D do mesmo exame, ou de outra série fina, no mesmo ponto. Y de novo volta às séries, no corte em que a cruz ficou. Com a comparação na tela, abre os MPR dos dois exames. |
| **G** | Mede: reconhece a medida pelas linhas, pelo ângulo ou pela área que você desenhou e copia o resultado. As ferramentas são as do IsiX: L comprimento, P ponto, A ângulo, E oval. Com o anterior ao lado e a lesão medida nos dois, escreve a comparação. |
| **K** | Abre as séries que ainda não passaram pela tela, na ordem do protocolo; repetido, traz as que nenhum protocolo pede. Coluna com o axial em partes (cervical e torácica, alto e baixo): passa para a parte seguinte, nas mesmas janelas. |
| **F** | Copia todas as frases do exame, na ordem do laudo. |
| **N X** | Conclui: avisa uma vez se ficou série sem abrir, copia as frases que ainda não foram copiadas, fecha o exame e os anteriores dele, marca "ditado" na lista do IsiX, conta o exame do dia e volta ao programa do laudo. Outro exame do mesmo dia do paciente, ainda sem laudo, continua na tela. |
| **N P** | Abre o próximo por laudar, na ordem da lista do IsiX. O que está na tela sai sem ser concluído, e N Z volta a ele. |
| **J** | Fecha as janelas de outros pacientes. |
| **N N** | Abre ou fecha o painel. |

## Quando o caso pede

| Tecla | O que faz |
| --- | --- |
| **N A** | ASPECTS |
| **N E** | Escalas visuais: Fazekas, GCA, MTA, Koedam |
| **N H** | Volume de hematoma (A x B x C x 0,52) |
| **N S** | Estenose carotídea (NASCET) |
| **N M** | Desvio da linha média |
| **N I** | Índice de Evans |
| **N C** | Corpo caloso: índice ou ângulo |
| **N R** | Níveis da coluna: um clique em cada disco do sagital, e todo corte axial do exame mostra em que nível está |
| **N V** | Volumetria (uso em pesquisa, não validado para diagnóstico) |
| **N L** | Lesões no FLAIR (uso em pesquisa, não validado para diagnóstico) |
| **N D** | Troca entre DF Star e Sabin |
| **N Z** | Volta ao exame que estava aberto antes deste, inclusive o que já foi concluído. Repita para alternar. |
| **N O** | Guarda a arrumação das janelas: os próximos exames do mesmo tipo abrem igual. De novo, volta à de fábrica. |

## Janelas de TC

Sobre uma TC, os números sozinhos. A opção pode ser desligada no painel; ⌃⌥ e o número funcionam sempre.

| 1 | 2 | 3 | 4 | 5 | 6 |
| --- | --- | --- | --- | --- | --- |
| encéfalo | AVC | subdural | osso | angio-TC | partes moles |
| 80 / 40 | 40 / 40 | 215 / 75 | 2800 / 600 | 700 / 200 | 350 / 50 |

Largura / centro.

## Do próprio IsiX

- **Option e a roda do mouse**, sobre uma série fina: corte grosso em MIP. Gire ao contrário para voltar ao corte original.
- **Enter** na lista de exames abre o exame marcado. Depois de N X, o marcado já é o próximo por laudar; **⌃⌥P** também
  o abre.
- **A roda do mouse** passa os cortes da imagem sob o ponteiro mesmo com o cursor no Laudite: dá para rolar ditando.
- **Visualizador 2D > Área da tela**: as imagens ocupam só uma parte da tela, com o Laudite no resto.

## O que desenhar

Com a ferramenta de comprimento do IsiX (tecla **L**):

- **Lesão (G):** uma ou duas linhas no maior corte; mais uma em outro plano, em qualquer janela do exame, dá as três medidas e o volume.
  Faltou um eixo, ou ficou ruim? Desenhe-o (ou apague e desenhe de novo) e aperte G outra vez: vale para a mesma lesão.
- **Índice de Evans (G):** a largura dos cornos frontais e o diâmetro interno do crânio.
- **Linha média (G):** uma linha na linha média e um ponto (tecla **P**) no septo pelúcido.
- **Tonsilas (G):** no sagital médio, a linha de McRae, do básion ao opístio, e um ponto (tecla **P**) na ponta da tonsila.
- **Corpo caloso (G):** o diâmetro anteroposterior e as espessuras do joelho, do corpo e do esplênio, no sagital médio.
- **Cobb (G):** na coluna, uma linha em cada platô.
- **Hematoma (N H):** dois eixos em um corte e o terceiro em outro plano.
- **Estenose (N S):** a menor luz e o calibre distal da carótida interna.

Com a oval do IsiX (tecla **E**):

- **Densidade ou ADC (G):** uma oval na lesão; outra igual no lado contralateral compara as duas.

Com as ferramentas de ângulo do IsiX:

- **Ângulo caloso (G):** ferramenta **Ângulo** (tecla **A**), no coronal: três cliques, com o vértice no segundo. No MPR, dê antes
  dois cliques no coronal: ele ocupa a janela, sem as linhas dos eixos, que prendem o clique.
- **Cobb (G):** ferramenta **Ângulo de Cobb**, na seta ao lado das ferramentas da barra: quatro cliques, dois em cada platô.
- **Outro ângulo (G):** sai só o número.

Com mais de uma lesão no corte, G mede uma por vez, a começar pela última desenhada. Uma linha que não passa pela lesão não entra na
medida, e o aviso diz. Para escolher, selecione as que valem (Shift e clique).

Nos níveis da coluna (**N R**) não se desenha nada: são cliques nos discos do sagital, a começar pelo que a imagem pede (L5-S1 ou
C2-C3). Enquanto se marca, **↑ ↓** trocam o nível, **C T L** a região, **⌫** desfaz, **Enter** ou um clique no axial termina e **Esc**
desiste. Com a coluna em duas janelas, as teclas valem para a da frente. Um nome com "?" pede para conferir: pode faltar um disco, ou as
duas contagens não combinam.
