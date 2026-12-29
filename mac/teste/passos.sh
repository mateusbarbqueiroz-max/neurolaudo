# Comandos para os passos da mesa de leitura (.github/workflows/mesa.yml), além dos de ui.sh. Tela de 1920 x 1080.

PROCESSO="IsiX DICOM Viewer.app/Contents/MacOS/"
fechar_isix() { pkill -f "$PROCESSO" 2>/dev/null; for i in $(seq 1 20); do pgrep -f "$PROCESSO" >/dev/null || return 0; sleep 0.5; done; pkill -9 -f "$PROCESSO"; sleep 1; }

# Abre o IsiX em português, com um banco de dados só do teste, o PACS de teste na lista de servidores e os links ligados.
abrir_isix() {
  local EXE; EXE="$APP/Contents/MacOS/$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$APP/Contents/Info.plist")"
  # O IsiX reabre um exame com as janelas de quando ele foi fechado; para ver a primeira abertura, isso fica desligado.
  defaults write "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/Info.plist")" automaticWorkspaceLoad -bool NO
  nohup "$EXE" -hideListenerError YES -moveToApplicationsFolderAlertSuppress YES -AppleLanguages '(pt-BR)' -AppleLocale pt_BR \
    -DATABASELOCATION 1 -DATABASELOCATIONURL "$BANCO" -DEFAULT_DATABASELOCATION 1 -DEFAULT_DATABASELOCATIONURL "$BANCO" \
    -AUTOCLEANINGSPACE NO -AUTOCLEANINGDATE NO -AUTOROUTINGACTIVATED NO -STORESCP YES -AETITLE ISIXTESTE -AEPORT 11113 \
    -SERVERS '({Activated = 1; AETitle = PACSFALSO; Address = "127.0.0.1"; Port = 11112; Description = "PACS de teste"; QR = 1; Send = 1; retrieveMode = 0; TransferSyntax = 0;})' \
    -publishDICOMBonjour NO -searchDICOMBonjour NO -checkForUpdatesPlugins NO -SUEnableAutomaticChecks NO -LinkSchemeSupport YES -httpXMLRPCServer NO \
    > "$RUNNER_TEMP/isix-saida.txt" 2>&1 &
  sleep 7; frente
}

# Compila o complemento que veio com o passo (CODIGO=1 em mesa.sh), instala e reabre o IsiX. Cerca de 30 s.
renovar() {
  local t=$SECONDS d B="$RAIZ/plugin/build/Products/Release/NeuroLaudo.isixplugin"
  for d in NeuroLaudo Config script; do rsync -a --delete "$RUNNER_TEMP/passos/codigo/$d" "$RAIZ/plugin/"; done
  rm -rf "$B"
  ( cd "$RAIZ/plugin" && script/build.sh --configuration Release --arch arm64 2>&1 ) | grep -E "error:|warning:" | sort -u \
    | sed "s|$RAIZ/plugin/NeuroLaudo/Sources/||" | head -30
  [ -d "$B" ] || { echo "NÃO COMPILOU ($((SECONDS - t)) s)"; return 1; }
  fechar_isix
  rm -rf "$HOME/Library/Application Support/IsiX/Plugins/NeuroLaudo.isixplugin"
  ditto "$B" "$HOME/Library/Application Support/IsiX/Plugins/NeuroLaudo.isixplugin"
  echo "compilado e instalado em $((SECONDS - t)) s"
  abrir_isix
}

# Quantas janelas de imagem há na tela.
imagens() { rato janelas | grep -c "| camada 0 | [0-9]*,\(104\|[2-9][0-9][0-9]\) \([2-9][0-9][0-9]\|1[0-9][0-9][0-9]\)x"; }
# Abre um exame de make_worklist.py pelo número de acesso (PL03261229), por link, e espera as janelas pararem de aparecer.
abrir() {
  local a=0 b=-1 i; open "isix://?methodName=DisplayStudy&AccessionNumber=$1"
  for i in $(seq 1 14); do sleep 0.7; a=$(imagens); [ "$a" -gt "${2:-1}" ] && [ "$a" = "$b" ] && break; b=$a; done
  echo "$1: $(imagens) janelas"
}
# Fecha todas as janelas de imagem (saindo da tela cheia, se for o caso) e espera sumirem.
fechar() {
  frente; rato janelas | grep -q "^myWindow" && { rato clique @600,600; sleep 0.2; sete 53; sleep 0.8; }
  fechar_tudo >/dev/null; local i; for i in $(seq 1 8); do [ "$(imagens)" = 0 ] && return 0; sleep 0.4; done; echo "ainda há $(imagens) janelas"
}
# Tecla pelo código, com ou sem modificador: sete 124 "command down" (124 é a seta para a direita, 123 para a esquerda).
sete() { local com=""; [ -n "${2:-}" ] && com=" using {$2}"; /usr/bin/osascript -e "tell application \"System Events\" to key code $1$com" 2>&1 || true; }
# Clica na janela do ponto x,y e avança N cortes.
meio() { rato clique @$1,$2; sleep 0.3; for i in $(seq 1 ${3:-19}); do rato tecla 124; done; sleep 0.5; }
# Hora exata, e as últimas linhas do registro do complemento com a hora.
agora() { python3 -c "import datetime; print(datetime.datetime.now().strftime('%H:%M:%S.%f')[:-3])"; }
diario() { log show --last "${1:-1m}" --style compact --predicate 'subsystem == "app.neurolaudo.isixplugin"' 2>/dev/null | cut -c12-24,81-230 | tail -"${2:-8}"; }

# Primeira vez: aceita os avisos do macOS e põe no IsiX os exames sintéticos.
preparar() {
  local r; for r in 1920x1080 1680x1050 1600x900; do rato resolucao $r | grep -q "troca: 0" && { echo "tela: $r"; break; }; done
  defaults write com.apple.dock autohide -bool true; killall Dock
  abrir_isix; permitir; sleep 1; frente
  open -a "$APP" "$EXAMES"/*/; sleep 4; clicar_isix "Copiar links"; sleep 14; permitir
  fechar; menu "Arquivo|File" "Mostrar janela do banco de dados|Show Database Window" >/dev/null; sleep 2; foto lista
}
