renovar
rato resolucao 1024x768; sleep 1; menu "Arquivo|File" "Fechar janela|Close Window" >/dev/null 2>&1; fechar; abrir PL01261229 6; rato clique @300,250; sleep 0.4; rato janelas | head -8; foto s0
rato resolucao 1920x1080; sleep 1; fechar; abrir PL01261229 6; meio 569 250 19; menu "ROI" "Excluir todos os ROIs desta série"; sleep 0.5; printf "" | pbcopy
teclar e; sleep 0.5; rato linha @494,393,506,401; sleep 0.6; rato linha @572,393,584,401; sleep 0.7; teclar g; sleep 0.9; echo "1. lesao e linha media: [$(pbpaste)]"; foto s1
sete 51; sleep 0.5; rato linha @646,393,658,401; sleep 0.7; teclar g; sleep 0.9; echo "2. lesao e o outro lado: [$(pbpaste)]"; foto s2
menu "ROI" "Excluir todos os ROIs desta série"
