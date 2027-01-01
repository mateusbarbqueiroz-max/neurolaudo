telas() { osascript "$RUNNER_TEMP/telas.scpt.txt" | grep -v '^    \[missing\|^ *$'; }
quem() { osascript -l JavaScript -e 'ObjC.import("AppKit"); $.NSWorkspace.sharedWorkspace.URLForApplicationToOpenURL($.NSURL.URLWithString("osirix://teste")).path.js'; }
frente; sleep 1
rato clique @721,797; sleep 0.6; rato clique @738,1046; sleep 0.6; foto marcado
echo "antes: $(quem)"
rato clique @1222,775; sleep 2; foto folha; telas | grep -v "Terminal\|runner" | head -40
osascript <<'EOF'
tell application "System Events" to tell process "IsiX DICOM Viewer"
  set saida to ""
  repeat with w in windows
    repeat with s in (sheets of w)
      repeat with e in (entire contents of s)
        try
          set saida to saida & (role of e) & " | " & (name of e as text) & " | " & (value of e as text) & " | " & (item 1 of (position of e)) & "," & (item 2 of (position of e)) & linefeed
        end try
      end repeat
    end repeat
  end repeat
  return saida
end tell
EOF
ID=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/Info.plist"); defaults read "$ID" | grep -i "link\|url\|xmlrpc" | head
