quem() { osascript -l JavaScript -e 'ObjC.import("AppKit"); $.NSWorkspace.sharedWorkspace.URLForApplicationToOpenURL($.NSURL.URLWithString("osirix://teste")).path.js'; }
frente; rato janelas | grep -v "Terminal\|Finder" | cut -c1-110 | head -4; foto antes
osascript <<'EOF'
tell application "System Events" to tell process "IsiX DICOM Viewer"
  set saida to ""
  repeat with w in windows
    set saida to saida & (name of w as text) & " " & ((item 1 of (position of w)) as text) & "," & ((item 2 of (position of w)) as text) & linefeed
  end repeat
  return saida
end tell
EOF
tail -3 "$RUNNER_TEMP/terminal.txt"
