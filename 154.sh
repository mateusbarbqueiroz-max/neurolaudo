fechar; menu "Arquivo|File" "Mostrar janela do banco de dados|Show Database Window" >/dev/null; sleep 1
/usr/bin/osascript <<'EOF'
tell application "System Events" to tell process "IsiX DICOM Viewer"
  set t to ""
  repeat with i in menu items of menu 1 of menu bar item "Rede" of menu bar 1
    try
      set t to t & (name of i) & linefeed
    end try
  end repeat
  return t
end tell
EOF
