REPO=ThalesMMS/IsiX-DICOM-Viewer-macOS
[ "$(uname -m)" = x86_64 ] && CHIP="Intel-Macs" || CHIP="Apple-Silicon"
NOME="$(gh api "repos/$REPO/releases/latest" --jq '[.assets[].name | select(test("'$CHIP'")) | select(endswith(".zip"))] | first')"; echo "escolhido: $NOME"
AQUI="$PWD"; cd ~/Downloads && curl -fsSL -o "$NOME" "https://github.com/$REPO/releases/latest/download/$NOME" && ditto -x -k "$NOME" . && ditto "IsiX DICOM Viewer.app" "/Applications/IsiX DICOM Viewer.app"; cd "$AQUI"
xattr -dr com.apple.quarantine "/Applications/IsiX DICOM Viewer.app"; sem_icones 2>/dev/null
cat > "$RUNNER_TEMP/telas.scpt.txt" <<'EOF'
tell application "System Events"
  set saida to ""
  repeat with p in (every process whose background only is false)
    try
      repeat with w in windows of p
        set saida to saida & (name of p) & " | " & (name of w as text) & linefeed
        try
          repeat with t in (static texts of w)
            set saida to saida & "    " & (value of t as text) & linefeed
          end repeat
          repeat with b in (buttons of w)
            set saida to saida & "    [" & (name of b as text) & "]" & linefeed
          end repeat
        end try
      end repeat
    end try
  end repeat
  return saida
end tell
EOF
telas() { osascript "$RUNNER_TEMP/telas.scpt.txt" | grep -v '^    \[missing\|^ *$'; }
ls -la ~ | head -30; ls -la ~/Documents | head
open "/Applications/IsiX DICOM Viewer.app"
for i in $(seq 1 60); do telas | grep -q "Usar documentos" && break; sleep 2; done; echo "pergunta em $((i * 2)) s"; telas | head -20; foto pergunta
clicar_isix "Escolher a pasta…"; sleep 4; telas | head -20; foto painel
