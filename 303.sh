fechar; renovar
abrir PL13261229 5; sleep 2
read X Y L A <<< "$(janela t2_tse_tra)"
rato clique "@$((X + L / 2)),$((Y + A - 100))"; sleep 1
rato clique "@$((X + 5 + (L - 12) * 13 / 19)),$((Y + 39))"; sleep 1.5
echo "--- par: U, ⌘→, ⌘←, U"
teclar u "control down, option down"; sleep 8; foto u1
osascript -e 'tell application "System Events" to key code 124 using command down'; sleep 7; foto u2
osascript -e 'tell application "System Events" to key code 123 using command down'; sleep 7; foto u3
teclar u "control down, option down"; sleep 6; foto u4
diario 1m 40
echo "--- todas as janelas: ⌘→ e ⌘← do IsiX"
osascript -e 'tell application "System Events" to key code 124 using command down'; sleep 7; foto w1; rato janelas | grep "(" | head -8
osascript -e 'tell application "System Events" to key code 123 using command down'; sleep 7; foto w2; rato janelas | grep "(" | head -8
diario 18s 40
