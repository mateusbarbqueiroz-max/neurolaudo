frente; sleep 1; menu "IsiX DICOM Viewer" "Ajustes…"; sleep 4; foto ajustes; rato janelas | grep -v "Finder\|Terminal" | cut -c1-120 | head -5
osascript <<'EOF'
tell application "System Events" to tell process "IsiX DICOM Viewer"
  set w to window 1
  set saida to (name of w as text) & linefeed
  repeat with e in (UI elements of w)
    try
      set saida to saida & (role of e) & " | " & (name of e as text) & " | " & (description of e as text) & " | " & ((position of e) as text) & linefeed
    end try
  end repeat
  return saida
end tell
EOF
