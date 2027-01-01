ID=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/Info.plist")
defaults read "$ID" | grep -n "NSToolbar Configuration\|TOOLBAR\|oolbar" | head -20
defaults export "$ID" p.plist; python3 - <<'EOF'
import plistlib
p=plistlib.load(open('p.plist','rb'))
for k,v in p.items():
    if 'oolbar' in k or 'TOOLBAR' in k or 'orkspace' in k: print(k,'=',str(v)[:900])
EOF
