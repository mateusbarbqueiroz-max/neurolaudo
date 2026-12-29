fechar; abrir PL04261229 4; rato janelas | grep "camada 0" | sed -n 3,9p; foto f-lombar
/usr/bin/osascript <<'FIM' 2>&1 | head -40
tell application "System Events" to tell process "IsiX DICOM Viewer"
  set saida to ""
  repeat with b in {"Visualizador 2D", "2D Viewer"}
    if exists (menu bar item (b as text) of menu bar 1) then
      repeat with mi in (get menu items of menu 1 of menu bar item (b as text) of menu bar 1)
        try
          set n to name of mi as text
          if n contains "erramenta" then
            set saida to saida & n & ": " & ((name of every menu item of menu 1 of mi) as text) & linefeed
          end if
        end try
      end repeat
    end if
  end repeat
  return saida
end tell
FIM
