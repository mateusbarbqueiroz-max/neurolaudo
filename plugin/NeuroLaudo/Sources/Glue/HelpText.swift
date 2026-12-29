//  NeuroLaudo — a ajuda, uma tela só: as letras e o que cada uma faz.

import Foundation

enum HelpText {
    static let text = """
        Sobre a imagem, aperte a letra:
          G   medir: reconhece a medida pelas linhas desenhadas e copia o resultado
          F   copiar todas as frases do exame, para colar no laudo
          K   abrir as séries que faltam, na ordem do protocolo da região
          U   exame anterior ao lado, no mesmo nível, rolando junto (U de novo: volta)
          J   fechar as janelas de outros pacientes
          N   mostrar as letras; N duas vezes abre o painel fixo

        N e depois:
          T   copiar técnica e exame anterior        X   concluir: copia, fecha e volta ao laudo
          A   ASPECTS                                E   escalas: Fazekas, GCA, MTA, Koedam
          S   estenose carotídea (NASCET)            H   volume de hematoma (A x B x C x 0,52)
          M   linha média                            I   índice de Evans
          C   índice do corpo caloso                 V   volumetria
          L   lesões no FLAIR                        D   trocar DF Star / Sabin

        Em qualquer janela do IsiX, inclusive o MPR e a lista de exames: ⌃⌥ e a mesma letra.
        Na TC: 1 encéfalo, 2 AVC, 3 subdural, 4 osso, 5 angio-TC, 6 partes moles.

        Como medir com G. Desenhe com a ferramenta de comprimento do IsiX (tecla L):
          • uma ou duas linhas no maior corte: tamanho de lesão; a terceira, em outro plano, dá o volume
          • cornos frontais e diâmetro interno do crânio: índice de Evans
          • uma linha na linha média e um ponto no septo pelúcido: desvio
          • quatro linhas no sagital médio: índice do corpo caloso
        Hematoma e estenose pedem a letra própria (H e S).

        Volumetria e lesões: uso em pesquisa, não validado para diagnóstico.
        """
}
