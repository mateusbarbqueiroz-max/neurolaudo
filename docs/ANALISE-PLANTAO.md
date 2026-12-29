# Análise: laudar 60 exames por dia com o IsiX e o NeuroLaudo

28 e 29/12/2026. O Claude usou o IsiX 6.2.2, em português, em um servidor Mac, como quem lauda 60 exames por dia: abrir,
ler, comparar com o anterior, medir, copiar para o laudo e passar ao próximo. Os exames são sintéticos (nenhum paciente).
As teclas estão em `docs/ATALHOS.md` e na folha `docs/atalhos.pdf`; o modo de usar, em `docs/GUIA-INSTALACAO.md`, Passo 7.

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

### Ler e comparar

| O que vi | O que mudou |
| --- | --- |
| Achar o anterior, pôr ao lado, alinhar corte, zoom e janela tomava vários cliques | **U** faz tudo de uma vez; **U** de novo volta |
| Se o anterior só estava no PACS, era preciso buscá-lo no sistema do hospital | **U** o traz do PACS. Uma opção do painel (desligada de fábrica) o traz sozinha |
| Podia servir de anterior um exame de outra parte do corpo (tórax para crânio, cervical para lombar) | Só vale a mesma parte do corpo, em outro dia, do mesmo paciente (número **e** nascimento ou nome) |
| Nomes de tabela ("RM - Coluna cervical ou dorsal ou lombar") não dizem qual foi feito | A região vem do nome das séries |
| O botão do PACS fecha o exame que se lia para abrir o antigo | Os dois ficam lado a lado |
| O painel fixo cobria parte das imagens | As imagens ficam ao lado dele |

### Medir

| O que vi | O que mudou |
| --- | --- |
| Era preciso achar o comando certo em três níveis de menu | **G** reconhece o que foi desenhado e copia a medida. Com os dois exames na tela, escreve hoje e antes |
| O resultado abria uma janela que pedia clique | Um aviso que some sozinho, com o texto já copiado |
| Escalas visuais e ASPECTS só com o mouse | Pelo teclado, e cada nota entra no texto na hora |

### Laudar e passar ao próximo

| O que vi | O que mudou |
| --- | --- |
| Técnica e exame anterior eram digitados | **N T** copia os dois, lidos do cabeçalho das imagens, no formato do DF Star ou do Sabin |
| Nada avisava de série não vista | **N X** avisa uma vez; a segunda conclui |
| Fechar tudo, voltar ao Laudite e achar o próximo eram passos separados | **N X** copia o texto, fecha, marca "ditado" na lista e volta ao Laudite. Na lista, ↓ e Enter abrem o próximo |
| Concluir fechava também o outro exame do mesmo dia | O outro exame do dia fica na tela, já arrumado |
| Fechar o exame errado obrigava a procurá-lo na lista | **N Z** traz de volta o último, no mesmo corte |

### O que podia levar a erro

- A volumetria que terminava com outro paciente na tela abria sem dizer de quem era. Agora diz o nome e não abre por cima.
- O painel das escalas e o do ASPECTS ficavam abertos por cima do paciente seguinte. Agora fecham junto com o exame.
- Um exame fechado com linhas desenhadas voltava sozinho para a tela 10 segundos depois. Corrigido.
- O mesmo número de paciente em duas clínicas misturava pacientes. Agora o nascimento ou o nome também precisa bater.

## Recursos do próprio IsiX que valem a pena

- **Visualizador 2D > Área da tela > Dois terços à esquerda** deixa as imagens de um lado e o Laudite do outro.
- **Option e a roda do mouse** sobre uma série fina engrossam o corte em MIP. Para SWI, escolha MinIP em **Slab espesso**.
- As séries do mesmo exame rolam juntas pela posição, sem ligar nada.

## Ideias que ficaram para você escolher

Não fiz porque dependem da sua rotina ou mudam o laudo:

1. **Ângulos por G**: ângulo caloso na RM de encéfalo e Cobb na coluna.
2. **Descida das tonsilas** em relação à linha de McRae, com duas marcas.
3. **ADC ou densidade média** de uma área desenhada, com o lado oposto para comparar.
4. **Nível das vértebras** escrito no corte axial da coluna, a partir de uma marca no sagital.
5. **Teclas que funcionam com o cursor no Laudite**, sem clicar na imagem. O painel já faz isso com um clique; uma tecla
   global pode brigar com as do Laudite.
