quem() { osascript -l JavaScript -e 'ObjC.import("AppKit"); $.NSWorkspace.sharedWorkspace.URLForApplicationToOpenURL($.NSURL.URLWithString("osirix://teste")).path.js'; }
frente; rato clique @728,330; sleep 2; rato clique @1222,775; sleep 2; foto folha
rato clique @776,458; sleep 2; echo "desmarcado: $(quem)"; foto folha2
rato clique @776,458; sleep 2; echo "marcado: $(quem)"
rato clique @1205,811; sleep 1; teclar w "command down"
echo "== motor"; for i in $(seq 1 40); do [ -f "$RUNNER_TEMP/terminal.txt.fim" ] && break; sleep 2; done; tail -14 "$RUNNER_TEMP/terminal.txt"; ls -la "$RUNNER_TEMP/terminal.txt.fim"; du -sh "$HOME/Library/Application Support/NeuroLaudo/motor"
