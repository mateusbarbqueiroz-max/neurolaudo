echo "Laudo de teste" > "$RUNNER_TEMP/laudo.txt"; open -a TextEdit "$RUNNER_TEMP/laudo.txt"; sleep 2.5; echo "na frente: $(foco)"
le() { local i; for i in $(seq 1 40); do sleep 0.6; [ "$(imagens)" -ge "$1" ] && break; done; sleep 2; echo "aberto às $(agora): $(imagens) janelas"; }
conclui() { frente; teclar n; sleep 0.3; teclar x; sleep 2; if [ "$(imagens)" -gt 0 ]; then teclar n; sleep 0.3; teclar x; sleep 2; fi; echo "concluído às $(agora): $(imagens) janelas; na frente: $(foco); lista na tela: $(rato janelas | grep -c '^banco DB')"; }
frente; menu "Arquivo|File" "Mostrar janela do banco de dados|Show Database Window" >/dev/null; sleep 1; rato clique @400,176; sleep 0.5; sete 36; le 2; conclui; foto real-1
frente; sleep 0.5; echo "voltei ao IsiX: $(foco)"; sete 36; le 3; conclui; foto real-2
frente; sleep 0.5; sete 36; le 4; conclui; foto real-3
diario 2m 12
