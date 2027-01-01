export SAIDA="$PWD"
# Um aviso do IsiX na tela enquanto um exame chega pelo botão do PACS: uma etapa de isix.yml. Com a limpeza automática do disco ligada,
# ele avisa o que apagou, ou que não achou o que apagar, e até o OK não arruma janelas: as séries ficavam em cascata no canto.
# Precisa de APP, RATO e RUNNER_TEMP. Nada é apagado: os exames do teste acabaram de entrar.
aqui="$RAIZ/mac/teste"
RAIZ="${RAIZ:-$(cd "$aqui/../.." && pwd)}"
BANCO="${BANCO:-$RUNNER_TEMP/banco}"
source "$aqui/ui.sh"
source "$aqui/passos.sh"

# O aviso do IsiX está na tela? Na lista de janelas, só ele fica na camada 8.
avisado() { rato janelas | grep -q "^ | camada 8 |"; }
# O do NeuroLaudo é a janelinha sem nome da camada 3. Antes, sumia em 7 segundos, com o exame ainda à espera.
dito() { rato janelas | grep -q "^ | camada 3 |"; }
calado() { for i in $(seq 1 10); do dito || return 0; sleep 2; done; return 1; }
esperou() { local n; n=$(imagens); echo "janelas de imagem: $n"; [ "$n" = 0 ] && anotado 1m "aviso do IsiX na tela: o exame espera"; }
arrumadas() { local l; l="$(lugares)"; echo "$l"; [ "$(grep -c . <<< "$l")" = "$1" ] && [ "$(cobertas <<< "$l")" = 0 ]; }

fechar_isix
LIMPEZA=YES abrir_isix
permitir
pacs P7010 0.05
link atual
for i in $(seq 1 40); do avisado && break; sleep 1; done
conferir "a limpeza do disco do IsiX mostra um aviso enquanto o exame chega" avisado
for i in $(seq 1 15); do anotado 1m "chegada em silêncio" && break; sleep 2; done
sleep 4
screencapture -x "$SAIDA/12-aviso-do-isix.png" || echo "captura falhou"
conferir "com um aviso do IsiX na tela, o exame que chega espera a resposta" esperou
conferir "o NeuroLaudo diz que o exame espera, e o aviso dele fica na tela" dito
for i in $(seq 1 5); do avisado || break; clicar_isix "OK"; sleep 2; done
for i in $(seq 1 40); do [ "$(lugares | grep -c .)" -ge 6 ] && break; sleep 1; done; sleep 4
screencapture -x "$SAIDA/12-aviso-respondido.png" || echo "captura falhou"
conferir "depois do OK, o exame abre arrumado" arrumadas 6
conferir "depois do OK, o aviso do NeuroLaudo some" calado
diario 2>/dev/null | tail -8 | cut -c1-200; rato janelas | head -12
