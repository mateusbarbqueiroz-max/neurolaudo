abrir PL04261229 4; sleep 1; frente; teclar n; sleep 0.15; teclar x; sleep 2.5; frente; teclar n; sleep 0.15; teclar x; sleep 0.2; teclar n; sleep 0.15; teclar x; sleep 2.5; echo "janelas: $(imagens)"; foto dupla
frente; sleep 0.5; sete 43 "command down"; sleep 3; rato janelas | head -4; foto ajustes
osascript -e 'tell application "System Events" to tell (first process whose name contains "IsiX") to get {name of every button of every toolbar of every window, name of every button of every UI element of every scroll area of every window}' 2>&1 | cut -c1-1500
diario 1m 8
