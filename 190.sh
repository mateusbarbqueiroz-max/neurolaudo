le() { local i; for i in $(seq 1 40); do sleep 0.6; [ "$(imagens)" -ge "$1" ] && break; done; sleep 1.5; echo "$2: $(imagens) janelas às $(agora)"; }
frente; menu "Arquivo|File" "Mostrar janela do banco de dados|Show Database Window" >/dev/null; sleep 1; rato janelas | head -1
abrir PL03261229 6; sleep 1; frente; teclar u; sleep 5; echo "com o anterior: $(imagens) janelas"; foto r-u; teclar u; sleep 6; echo "de volta: $(imagens) janelas"
teclar n; sleep 0.3; teclar x; sleep 2; [ "$(imagens)" -gt 0 ] && { teclar n; sleep 0.3; teclar x; sleep 2; }; echo "concluído: $(imagens) janelas; na frente: $(foco)"
frente; sleep 0.4; teclar z "control down, option down"; le 6 "N Z na lista"; teclar n; sleep 0.3; teclar x; sleep 2; [ "$(imagens)" -gt 0 ] && { teclar n; sleep 0.3; teclar x; sleep 2; }; echo "concluído de novo: $(imagens) janelas; na frente: $(foco)"; foto r-fim
diario 2m 16
