# Auxiliares de tela dos testes no servidor Mac: menus, janelas, capturas e registro do complemento.
# Uso: source mac/teste/ui.sh (o programa `rato`, de rato.swift, precisa estar compilado em $RATO).
RATO="${RATO:-${RUNNER_TEMP:-/tmp}/rato}"
rato() { "$RATO" "$@"; }
# Pelo processo, e não pelo nome do programa: um nome que o macOS não conhece abre uma pergunta e trava o teste.
frente() { /usr/bin/osascript -e 'tell application "System Events" to set frontmost of process "IsiX DICOM Viewer" to true' >/dev/null 2>&1 || true; }
# No Mac Intel virtual com macOS 26, o serviço que desenha os ícones cai sem parar (placa de vídeo virtual) e o IsiX fica preso
# ao abrir, à espera do próprio ícone. Sem o serviço ele abre.
sem_icones() {
  [ "$(uname -m)" = x86_64 ] || return 0
  local s; s="gui/$(id -u)/com.apple.iconservices.iconservicesagent"
  launchctl bootout "$s" 2>/dev/null; launchctl disable "$s"
}
foto() { screencapture -x -t jpg "${1:-tela}.jpg" || echo "captura falhou"; }
# As duas telas: NOME-1.jpg e NOME-2.jpg.
fotos() { screencapture -x -t jpg "${1:-tela}-1.jpg" "${1:-tela}-2.jpg" || echo "captura falhou"; }
# Liga uma segunda tela virtual, à direita da que o servidor tem (largura e altura em pontos; outro par, outra tela). O programa fica
# rodando: é ele que as mantém. Chamada de novo, troca as que havia.
# segunda_tela [retina] [so] LARGURA ALTURA: retina tem escala 2, como a tela de um MacBook; so a deixa como única (no Intel, não pega).
segunda_tela() {
    local aqui="${RAIZ:-$PWD}/mac/teste/tela.m" pronto="${RUNNER_TEMP:-/tmp}/tela"
    [ -x "$pronto" ] || clang -fobjc-arc -framework Foundation -framework CoreGraphics -o "$pronto" "$aqui" || return 1
    [ $# -gt 0 ] || set -- 2560 1440
    pkill -x tela && sleep 2; rm -f "$pronto.txt"
    ( nohup "$pronto" "$@" > "$pronto.txt" 2>&1 & )
    for i in $(seq 1 20); do [ -s "$pronto.txt" ] && break; sleep 0.5; done
    cat "$pronto.txt"; sleep 2; rato telas | grep "^tela"
}
teclar() { local com=""; [ -n "${2:-}" ] && com=" using {$2}"; /usr/bin/osascript -e "tell application \"System Events\" to keystroke \"$1\"$com" 2>&1 || true; }
# ESPERA=3 (o teste completo no Mac Intel virtual, bem mais lento): as esperas e os trechos do registro ficam três vezes maiores.
[ "${ESPERA:-1}" = 1 ] || sleep() { command sleep "$(awk "BEGIN { print $1 * $ESPERA }")"; }
prazo() { local n="${1%m}"; [ "$n" = "$1" ] || n=$((n * 60)); echo $((n * ${ESPERA:-1})); }
registro() { log show --last "$(prazo "${1:-1m}")" --style compact --predicate 'subsystem == "app.neurolaudo.isixplugin"' 2>/dev/null | grep -v "^Timestamp" | sed 's/^.*isixplugin[^ ]* *//' || true; }

# Conferências do teste automático: cada uma vira uma linha de conferencias.txt, e o último passo do teste falha se alguma
# não passou. conferir "o que se espera" COMANDO…; os comandos: copiado PADRÃO, anotado TEMPO TEXTO, sem_anotar TEMPO TEXTO.
conferir() {
  local nome="$1" linha visto; shift
  if visto=$("$@"); then linha="OK      $nome"; else linha="FALHOU  $nome"; echo "::warning::não passou: $nome"; head -c 600 <<< "$visto"; fi
  echo "$linha" | tee -a "${SAIDA:-.}/conferencias.txt"
}
copiado() { pbpaste | grep -q -- "$1"; }
anotado() { registro "$1" | grep -q -- "$2"; }
sem_anotar() { ! anotado "$@"; }

# Aceita os avisos do macOS (fora do IsiX).
permitir() {
  /usr/bin/osascript 2>&1 <<'EOF' || true
tell application "System Events"
  set achados to {}
  repeat with p in (every process)
    try
      if (name of p as text) is not "IsiX DICOM Viewer" then
        repeat with w in (every window of p)
          repeat with nome in {"Allow", "Permitir", "OK"}
            try
              if exists (button (nome as text) of w) then
                click button (nome as text) of w
                set end of achados to ((name of p as text) & ": " & (nome as text))
              end if
            end try
          end repeat
        end repeat
      end if
    end try
  end repeat
  return achados
end tell
EOF
}

# Janelas do IsiX, com textos e botões de cada uma e das folhas presas nelas.
janelas() {
  /usr/bin/osascript 2>&1 <<'EOF' || true
tell application "System Events"
  if not (exists process "IsiX DICOM Viewer") then return "processo do IsiX não encontrado"
  tell process "IsiX DICOM Viewer"
    set saida to "janelas do IsiX: " & (count of windows) & linefeed
    repeat with w in windows
      set saida to saida & "- " & (name of w as text) & linefeed
      try
        set saida to saida & "    textos: " & (value of every static text of w as text) & linefeed
      end try
      try
        set saida to saida & "    botões: " & (name of every button of w as text) & linefeed
      end try
      try
        repeat with s in (sheets of w)
          set saida to saida & "    folha, textos: " & (value of every static text of s as text) & linefeed
          set saida to saida & "    folha, botões: " & (name of every button of s as text) & linefeed
        end repeat
      end try
    end repeat
    return saida
  end tell
end tell
EOF
}

# Clica em um botão de uma janela (ou folha) do IsiX.
clicar_isix() {
  /usr/bin/osascript - "$1" 2>&1 <<'EOF' || true
on run argv
  set alvo to item 1 of argv
  tell application "System Events" to tell process "IsiX DICOM Viewer"
    repeat with w in windows
      try
        if exists (button alvo of w) then
          click button alvo of w
          return "clicado: " & alvo
        end if
      end try
      try
        repeat with s in (sheets of w)
          if exists (button alvo of s) then
            click button alvo of s
            return "clicado na folha: " & alvo
          end if
        end repeat
      end try
    end repeat
  end tell
  return "botão não encontrado: " & alvo
end run
EOF
}

# Clica em um caminho de menu: menu "Janela" "Fechar todos os visualizadores". Cada nível aceita "pt|en".
menu() {
  /usr/bin/osascript - "$@" 2>&1 <<'EOF' || true
on achar(donos, nomes)
  set AppleScript's text item delimiters to "|"
  set partes to text items of nomes
  tell application "System Events"
    repeat with n in partes
      if exists (menu item (n as text) of donos) then return menu item (n as text) of donos
    end repeat
  end tell
  error "sem o item: " & nomes
end achar
on run argv
  set AppleScript's text item delimiters to "|"
  set barras to text items of (item 1 of argv)
  tell application "System Events" to tell process "IsiX DICOM Viewer"
    set atual to missing value
    repeat with b in barras
      if exists (menu bar item (b as text) of menu bar 1) then set atual to menu 1 of menu bar item (b as text) of menu bar 1
    end repeat
    if atual is missing value then return "sem o menu: " & (item 1 of argv)
    repeat with i from 2 to count of argv
      set alvo to my achar(atual, item i of argv)
      if i is (count of argv) then
        if not (enabled of alvo) then return "item desligado: " & (item i of argv)
        click alvo
        return "menu: " & (item i of argv)
      end if
      set atual to menu 1 of alvo
    end repeat
  end tell
end run
EOF
}
filtros() { menu "Plug-ins|Plugins" "Filtros de imagem|Image Filters" "$1"; }
medidas() { menu "Plug-ins|Plugins" "Ferramentas de ROI|ROI Tools" "$1"; }
exames() { menu "Plug-ins|Plugins" "Banco de dados|Database" "$1"; }
outros() { menu "Plug-ins|Plugins" "Outros|Others" "$1"; }
fechar_tudo() { menu "Janela|Window" "Fechar todos os visualizadores|Close All Viewers"; }
lado_a_lado() { menu "Janela|Window" "Janelas do visualizador 2D lado a lado|Tile 2D Viewer Windows"; }

# Responde a uma pergunta do IsiX: clica no botão que tem um destes nomes, em português ou em inglês.
responder() {
  /usr/bin/osascript - "$1" 2>&1 <<'EOF' || true
on run argv
  set AppleScript's text item delimiters to "|"
  set nomes to text items of (item 1 of argv)
  tell application "System Events" to tell process "IsiX DICOM Viewer"
    repeat with w in (get windows)
      repeat with n in nomes
        try
          if exists button (n as text) of w then
            click button (n as text) of w
            return "respondido: " & n
          end if
        end try
      end repeat
    end repeat
  end tell
  return "nenhuma pergunta com " & (item 1 of argv)
end run
EOF
}

# Há exatamente este número de MPR abertos? quantos_mpr N
quantos_mpr() { local l n; l="$(rato janelas | grep "^MPR: .*| camada 0 |")"; n=$(grep -c . <<< "$l"); echo "${l:-nenhum MPR}"; [ "$n" = "$1" ]; }

# Onde está a janela de imagem de uma série, em pontos da tela: x y largura altura. Se dois exames a mostram, a da esquerda.
janela() { rato janelas | awk -F ' [|] ' -v n="$1" 'index($1, n) == 1 && $2 == "camada 0" { gsub(/[,x]/, " ", $3); print $3 }' | sort -n | head -1; }
# O ponto da tela de um pixel (coluna, linha) da imagem de 128 x 128 desta série, ajustada à janela. A tela dos servidores varia.
na_imagem() {
  janela "$1" | awk -v c="$2" -v r="$3" '{ v = $4 - 47; e = ($3 < v ? $3 : v) / 128
    printf "@%.0f,%.0f\n", $1 + $3 / 2 + (c - 64) * e, $2 + 47 + v / 2 + (r - 64) * e }'
}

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

# O painel fixo está à mostra e nenhuma janela de imagem passa por baixo dele (painel encostado à direita)?
ao_lado() {
  rato janelas | awk -F ' [|] ' '
    { split($3, p, /[, x]/) }
    $1 == "NeuroLaudo" { painel = p[1] }
    $2 == "camada 0" && p[3] >= 140 && p[4] >= 200 && $1 !~ /myWindow| DB$/ { d = p[1] + p[3]; if (d > direita) direita = d }
    # O IsiX não faz uma janela com menos de 200 pontos de largura: na tela de 1024, três lado a lado passam 4 pontos do lugar delas.
    END { print "imagens até " direita ", painel a partir de " painel; exit !(painel > 0 && direita > 0 && direita <= painel + 10) }'
}

# Itens de um submenu do menu Plugins, com o atalho de cada um.
menus() {
  /usr/bin/osascript 2>&1 <<'EOF' || true
tell application "System Events" to tell process "IsiX DICOM Viewer"
  set saida to ""
  repeat with b in {"Plug-ins", "Plugins"}
    if exists (menu bar item (b as text) of menu bar 1) then
      repeat with mi in (get menu items of menu 1 of menu bar item (b as text) of menu bar 1)
        set saida to saida & (name of mi as text) & linefeed
        try
          repeat with s in (get menu items of menu 1 of mi)
            set tecla to ""
            try
              set tecla to (value of attribute "AXMenuItemCmdChar" of s as text) & "/" & (value of attribute "AXMenuItemCmdModifiers" of s as text)
            end try
            set saida to saida & "    " & (name of s as text) & "   [" & tecla & "]" & linefeed
          end repeat
        end try
      end repeat
    end if
  end repeat
  return saida
end tell
EOF
}
