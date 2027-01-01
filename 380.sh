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
rato clique @1018,459; t=$SECONDS
for i in $(seq 1 60); do pgrep -f "$PROCESSO" >/dev/null && break; sleep 0.5; done; echo "o processo apareceu em $((SECONDS - t)) s"
for i in 1 2 3 4; do sleep 4; foto pergunta$i; rato janelas | grep -v "Finder" | cut -c1-140 | head -8; echo --; done
osascript "$RUNNER_TEMP/telas.scpt.txt" | grep -v '^    \[missing'
