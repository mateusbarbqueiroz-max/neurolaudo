source "$RUNNER_TEMP/reais.sh"
cat > "$RUNNER_TEMP/cortes.applescript" <<'AS'
set saida to ""
tell application "System Events" to tell (first process whose name contains "IsiX")
  repeat with w in (get windows)
    try
      set nome to name of w
      set achados to sliders of w
      if (count of achados) = 0 then set achados to (sliders of groups of w)
      repeat with s in achados
        try
          set saida to saida & "    " & nome & " : " & (value of s as text) & " de " & (value of attribute "AXMaxValue" of s as text) & linefeed
        end try
      end repeat
      if (count of achados) = 0 then set saida to saida & "    " & nome & " : sem slider; " & (role of UI elements of w as text) & linefeed
    end try
  end repeat
end tell
return saida
AS
cortes() { /usr/bin/osascript "$RUNNER_TEMP/cortes.applescript" 2>&1 | sort | cut -c1-200; }
declare -f cortes >> "$RUNNER_TEMP/reais.sh"
fechar; abre cervical-siemens-2; echo "-- cortes"; time cortes
