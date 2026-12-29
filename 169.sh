grep -v "DEBUG\|A-ASSOC\|Presentation\|Transfer\|Context" "$RUNNER_TEMP/isix-saida.txt" | head -30 | cut -c1-220
/usr/bin/osascript <<'EOF'
tell application "System Events" to tell process "IsiX DICOM Viewer"
  set t to "janelas: " & (count of windows) & linefeed
  repeat with w in windows
    try
      set t to t & (name of w) & " | " & (role description of w) & " | " & (value of attribute "AXMinimized" of w) & linefeed
    end try
  end repeat
  return t
end tell
EOF
defaults read thalesmms.isis.workstation DBWindowFrame; defaults read thalesmms.isis.workstation 2>/dev/null | grep -iE "screen" | cut -c1-160 | head
fechar_isix; open -a "$APP" --args -DATABASELOCATION 1 -DATABASELOCATIONURL "$BANCO" -DEFAULT_DATABASELOCATION 1 -DEFAULT_DATABASELOCATIONURL "$BANCO" -AppleLanguages '(pt-BR)'; sleep 12; echo "aberto pelo macOS: $(rato janelas | head -3 | tr '\n' ';')"; foto aberto
