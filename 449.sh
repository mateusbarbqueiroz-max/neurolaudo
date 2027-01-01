telas() { osascript "$RUNNER_TEMP/telas.scpt.txt" | grep -v '^    \[missing\|^ *$'; }
B=~/"Exames/IsiX Data/Database.sql"; q() { sqlite3 -readonly "$B" "$1"; }
clicar_isix "OK"; sleep 2; fechar; sleep 2; frente; telas | head -6
echo "== arrastar para o álbum, devagar"; rato clique @346,175; sleep 1
osascript -l JavaScript -e '
ObjC.import("CoreGraphics");
function ev(t, x, y) { var e = $.CGEventCreateMouseEvent($(), t, {x: x, y: y}, 0); $.CGEventPost(0, e); }
ev(5, 346, 175); delay(0.3); ev(1, 346, 175); delay(0.6);
for (var i = 1; i <= 40; i++) { ev(6, 346 - 256 * i / 40, 175 + 42 * i / 40); delay(0.04); }
delay(0.8); ev(6, 91, 216); delay(0.5); ev(2, 90, 217);'; sleep 3; foto album
echo "em álbum: $(q 'select ZACCESSIONNUMBER, ZALBUM.ZNAME from Z_1STUDIES join ZSTUDY on ZSTUDY.Z_PK=Z_5STUDIES join ZALBUM on ZALBUM.Z_PK=Z_1ALBUMS')"
