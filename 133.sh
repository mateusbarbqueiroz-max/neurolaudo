# Exame fechado com linha desenhada: não volta sozinho. E o formato do tempo do `log show`.
fechar; abrir PL09261229 2
rato clique @500,600; sleep 0.4; teclar l; sleep 0.5; rato linha @400,500,520,500; sleep 1.5; foto linha
fechar; echo "fechado às $(agora)"; sleep 28; echo "janelas depois de 28 s: $(imagens)"; foto fechado; diario 1m 8
P='subsystem == "app.neurolaudo.isixplugin"'
echo "20: $(log show --last 20 --style compact --predicate "$P" 2>&1 | wc -l)  20s: $(log show --last 20s --style compact --predicate "$P" 2>&1 | wc -l)  1m: $(log show --last 1m --style compact --predicate "$P" 2>&1 | wc -l)"
