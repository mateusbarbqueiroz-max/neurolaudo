le() { local i; for i in $(seq 1 30); do sleep 0.6; [ "$(imagens)" -ge "$1" ] && break; done; sleep 1.5; }
conclui() { teclar n; sleep 0.3; teclar x; sleep 1.5; if [ "$(imagens)" -gt 0 ]; then teclar n; sleep 0.3; teclar x; sleep 2; fi; echo "às $(agora): $(imagens) janelas"; }
for n in 4 3 4; do sete 36; le $n; conclui; done; foto fim
diario 2m 14 | grep -v "PACS"; ps -o rss= -p $(pgrep -f "IsiX DICOM Viewer.app/Contents/MacOS/") | awk '{printf "memória %d MB\n", $1/1024}'
