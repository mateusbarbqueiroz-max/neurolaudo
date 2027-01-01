telas() { osascript "$RUNNER_TEMP/telas.scpt.txt" | grep -v '^    \[missing\|^ *$'; }
# Um "OsiriX MD" de mentira: só existe para disputar os links osirix:// e anotar os que recebe.
F="/Applications/OsiriX MD.app"
osacompile -o "$F" -e 'on open location u' -e 'do shell script "echo " & quoted form of u & " >> /tmp/osirix-recebeu.txt"' -e 'end open location' -e 'on run' -e 'end run'
P="$F/Contents/Info.plist"
/usr/libexec/PlistBuddy -c 'Delete :CFBundleIdentifier' "$P" 2>/dev/null
/usr/libexec/PlistBuddy -c 'Add :CFBundleIdentifier string com.rossetantoine.osirixmd' -c 'Add :CFBundleURLTypes array' -c 'Add :CFBundleURLTypes:0 dict' \
  -c 'Add :CFBundleURLTypes:0:CFBundleURLName string osirix' -c 'Add :CFBundleURLTypes:0:CFBundleURLSchemes array' -c 'Add :CFBundleURLTypes:0:CFBundleURLSchemes:0 string osirix' "$P"
codesign --force --sign - "$F"; /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$F"
osascript -e 'id of app "OsiriX MD"'
echo "== quem está com o botão"; no_terminal 3 30
echo "== devolver ao OsiriX MD"; no_terminal 4 30; foto devolver; telas | head -12
no_terminal 3 30
echo "== abrir o IsiX já com o complemento"; open "/Applications/IsiX DICOM Viewer.app"
for i in 1 2 3 4; do sleep 5; echo "-- $((i * 5)) s"; rato janelas | grep -v "Finder\|Terminal" | cut -c1-120 | head -6; done; telas | head -30; foto com_complemento
