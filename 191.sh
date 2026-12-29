le() { local i; for i in $(seq 1 45); do sleep 0.6; [ "$(imagens)" -ge "$1" ] && break; done; sleep 2.5; echo "$2: $(imagens) janelas às $(agora)"; }
pacs P7113 0.01; sleep 1; echo "botão do PACS às $(agora)"; link atual; le 6 "exame de hoje pelo botão"; foto p-atual
link anterior; sleep 14; echo "depois do botão no antigo: $(imagens) janelas"; foto p-antigo
teclar u; sleep 5; echo "U: $(imagens) janelas"
teclar n; sleep 0.3; teclar x; sleep 2; [ "$(imagens)" -gt 0 ] && { teclar n; sleep 0.3; teclar x; sleep 2; }; echo "concluído: $(imagens) janelas; na frente: $(foco)"; foto p-fim
diario 100s 16
