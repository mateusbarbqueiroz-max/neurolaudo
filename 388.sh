telas() { osascript "$RUNNER_TEMP/telas.scpt.txt" | grep -v '^    \[missing\|^ *$'; }
quem() { osascript -l JavaScript -e 'ObjC.import("AppKit"); $.NSWorkspace.sharedWorkspace.URLForApplicationToOpenURL($.NSURL.URLWithString("osirix://teste")).path.js'; }
frente; sleep 1
rato clique @776,458; sleep 2; echo "marcado: $(quem)"; foto folha1; telas | grep -v "Terminal\|runner" | head -12
rato clique @776,458; sleep 2; echo "desmarcado: $(quem)"; foto folha2
rato clique @1205,811; sleep 1; echo "== fechar e abrir o IsiX"
teclar q "command down"; for i in $(seq 1 20); do pgrep -f "$PROCESSO" >/dev/null || break; sleep 0.5; done
open "$APP"; sleep 9; foto aviso; telas | grep -v "Terminal\|runner" | head -24
