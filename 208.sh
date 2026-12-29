le() { local i; for i in $(seq 1 45); do sleep 0.6; [ "$(imagens)" -ge "$1" ] && break; done; sleep 2.5; echo "$2: $(imagens) janelas às $(agora)"; }
frente; teclar n; sleep 0.3; teclar x; sleep 2; [ "$(imagens)" -gt 0 ] && { teclar n; sleep 0.3; teclar x; sleep 2; }; echo "concluído: $(imagens) janelas"
pacs P8002 0.04; echo "botão às $(agora)"; link atual; le 6 "botão antes de a busca trazer"; foto r-atual
sleep 8; frente; teclar u; sleep 10; echo "U: $(imagens) janelas"; foto r-u
diario 80s 16
