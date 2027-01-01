telas() { osascript "$RUNNER_TEMP/telas.scpt.txt" | grep -v '^    \[missing\|^ *$'; }
quem() { osascript -l JavaScript -e 'ObjC.import("AppKit"); $.NSWorkspace.sharedWorkspace.URLForApplicationToOpenURL($.NSURL.URLWithString("osirix://teste")).path.js'; }
clicar_isix "Tornar o IsiX o padrão"; sleep 2; echo "depois do aviso: $(quem)"; telas | grep -v "Terminal\|runner" | head
frente; menu "Plug-ins" "Gerenciador de plug-ins..." ; sleep 3; foto gerenciador; telas | grep -v "Terminal\|runner" | head -30
ls "$EXAMES" | head; python3 -c "import pynetdicom; print('pynetdicom', pynetdicom.__version__)"
