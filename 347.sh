source "$RUNNER_TEMP/reais.sh"
unset -f cortes
# Em que corte está cada janela de imagem, pela barra dos cortes: "série : corte de último", contados de 0, na ordem da tela.
cortes() {
  /usr/bin/osascript 2>/dev/null <<'EOF' | sort
set saida to ""
tell application "System Events"
  set isix to first process whose name is "IsiX DICOM Viewer"
  repeat with w in (get windows of isix)
    try
      set nome to (name of w) as text
      repeat with g in (get splitter groups of w)
        set barras to (get sliders of g)
        repeat with h in (get UI elements of g)
          try
            set barras to barras & (get sliders of h)
          end try
        end repeat
        repeat with b in barras
          try
            set saida to saida & nome & " : " & (value of b as integer) & " de " & (value of attribute "AXMaxValue" of b as integer) & linefeed
          end try
        end repeat
      end repeat
    end try
  end repeat
end tell
return saida
EOF
}
# A série $1 está no corte do meio?
no_meio() {
  cortes | tee /dev/stderr | awk -F ' : ' -v n="$1" 'index($1, n) == 1 { split($2, c, " de "); d = 2 * c[1] - c[2]; if (d * d <= 4) certo = 1 } END { exit !certo }'
}


fechar > /dev/null
python3 engine/scripts/make_worklist.py "$RUNNER_TEMP/p14" rm-coluna-partes > /dev/null 2>&1 || ls
L=$(find "$RUNNER_TEMP/p14" -type d -name 01 | head -1); rm -f "$L"/IM000[1-4].dcm; ls "$L" | tr '\n' ' '
marca; open -a "$APP" "$RUNNER_TEMP/p14"; sleep 15; clicar_isix "Copy Links"; clicar_isix "Copiar Links"; ate "protocolo |não foi arrumado|recebido aberto" 60; calma 60
novas 6
for s in "Sag T2 FSE" "Sag T1 FSE" "Sag STIR"; do conferir "$s começa na linha média" no_meio "$s"; done
