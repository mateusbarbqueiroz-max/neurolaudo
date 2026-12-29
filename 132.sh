fechar; abrir PL10261229A 3
menu "Arquivo|File" "Mostrar janela do banco de dados|Show Database Window" >/dev/null; sleep 1.5; rato duplo @300,422; sleep 9
rato clique @1000,400; sleep 0.6; teclar n; sleep 0.3; teclar x; sleep 3; foto x1; [ "$(imagens)" -ge 5 ] && { teclar n; sleep 0.3; teclar x; }
sleep 12; foto x2; rato janelas | grep "camada 0" | head -9
rato clique @400,400; sleep 0.4; teclar u; sleep 8; foto x3; rato janelas | grep "camada 0" | head -4; diario 1m 12
