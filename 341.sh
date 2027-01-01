source "$RUNNER_TEMP/reais.sh"
cat > "$RUNNER_TEMP/cortes.applescript" <<'AS'
set saida to ""
tell application "System Events"
  set p to first process whose name contains "IsiX"
  repeat with w in (get windows of p)
    try
      set nome to (name of w) as text
      if nome is not "" and nome is not "missing value" and nome does not contain "banco DB" then
        set achados to {}
        repeat with g in (get splitter groups of w)
          set achados to achados & (get sliders of g)
          repeat with h in (get UI elements of g)
            try
              set achados to achados & (get sliders of h)
            end try
          end repeat
        end repeat
        repeat with s in achados
          try
            set saida to saida & "    " & nome & " : " & (value of s as text) & " de " & (value of attribute "AXMaxValue" of s as text) & linefeed
          end try
        end repeat
        if (count of achados) = 0 then set saida to saida & "    " & nome & " : sem slider; " & (role of UI elements of splitter group 1 of w as text) & linefeed
      end if
    end try
  end repeat
end tell
return saida
AS
cortes
