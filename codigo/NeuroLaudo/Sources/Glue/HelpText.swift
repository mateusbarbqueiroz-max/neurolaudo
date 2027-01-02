//  NeuroLaudo — a ajuda, uma tela só: as letras e o que cada uma faz.

import Foundation

enum HelpText {
    static let text = """
        Sobre a imagem, aperte a letra:
          G   medir: reconhece a medida pelas linhas desenhadas e copia o resultado
          F   copiar todas as frases do exame, para colar no laudo
          K   abrir as séries que faltam, na ordem do protocolo da região
              coluna com o axial em partes: passa para a próxima parte, nas mesmas janelas
          U   exame anterior ao lado, no mesmo nível, rolando junto (U de novo: volta)
              se ele não está neste Mac, U o traz do PACS
              no MPR do crânio: o MPR dele ao lado, alinhado, ou a série, se só tem cortes grossos; um acompanha o outro
          Y   MPR com a cruz no ponto em que está o ponteiro; de uma série de cortes grossos, o do T1 3D do exame
              Y de novo volta às séries, no corte em que a cruz ficou; com a comparação na tela, os MPR dos dois exames
          J   fechar as janelas de outros pacientes
          N   mostrar as letras; N duas vezes abre o painel fixo

        N e depois:
          T   copiar técnica e exame anterior        X   concluir: copia, fecha e volta ao laudo
          A   ASPECTS                                E   escalas: Fazekas, GCA, MTA, Koedam
          S   estenose carotídea (NASCET)            H   volume de hematoma (A x B x C x 0,52)
          M   linha média                            I   índice de Evans
          C   corpo caloso: índice ou ângulo         V   volumetria
          L   lesões no FLAIR                        D   trocar DF Star / Sabin
          R   níveis da coluna: um clique em cada disco do sagital, e todo corte axial mostra em que nível está
          O   guardar a arrumação das janelas: os próximos exames deste tipo abrem igual
          Z   voltar ao exame que estava aberto antes deste, inclusive o que já foi concluído
          P   próximo por laudar, na ordem da lista do IsiX; o que está na tela sai sem ser concluído

        No MPR 3D valem as mesmas letras. Em qualquer janela do IsiX, inclusive a lista de exames: ⌃⌥ e a letra.
        Com o cursor no Laudite, sem clicar na imagem: também, se a opção do painel estiver ligada.
        Na TC: 1 encéfalo, 2 AVC, 3 subdural, 4 osso, 5 angio-TC, 6 partes moles.
        Do próprio IsiX: Option e a roda do mouse, corte grosso em MIP.
        Na lista de exames, depois de concluir, Enter ou ⌃⌥P abre o próximo por laudar.

        Como medir com G. Desenhe com a ferramenta de comprimento do IsiX (tecla L):
          • uma ou duas linhas no maior corte: tamanho de lesão
          • mais uma linha em outro plano, em qualquer janela do exame: três medidas e volume
          • cornos frontais e diâmetro interno do crânio: índice de Evans
          • uma linha na linha média e um ponto (tecla P) no septo pelúcido: desvio
          • no sagital, a linha de McRae, do básion ao opístio, e um ponto na ponta da tonsila: descida das tonsilas
          • quatro linhas no sagital médio: índice do corpo caloso
          • ferramenta Ângulo (tecla A), no coronal, vértice no segundo clique: ângulo caloso
          • na coluna, uma linha em cada platô ou a ferramenta Ângulo de Cobb: Cobb
          • uma oval (tecla E): densidade na TC, ADC no mapa da difusão. Outra no lado contralateral: compara as duas
        No MPR, os eixos prendem o clique: dois cliques no plano o ampliam, sem eles.
        Níveis da coluna (R): comece pelo disco que a imagem pede, L5-S1 ou C2-C3. ↑ e ↓ trocam o nível, C, T e L a região;
        ⌫ desfaz, Enter ou um clique no axial termina, Esc desiste. Vale também no MPR. Com a coluna em duas janelas, as
        teclas valem para a da frente; um nome com "?" pede para conferir: pode faltar um disco, ou as duas contagens não combinam.
        Faltou um eixo, ou ficou ruim? Desenhe-o (ou apague e desenhe de novo) e G outra vez.
        Mais de uma lesão no corte: G mede uma por vez. Para escolher as linhas, Shift e clique.
        H e S pedem a letra própria. H: três linhas, duas em um corte e uma em outro plano.
        S: a menor luz e o calibre distal da carótida interna.
        Com o exame anterior ao lado (U), meça nos dois e aperte G: a frase já sai comparada.
        O anterior trazido pelo botão do PACS entra sozinho ao lado do exame que você lia.

        Volumetria e lesões: uso em pesquisa, não validado para diagnóstico.
        """
}
