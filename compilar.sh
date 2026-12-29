# Compila o complemento com o código deste ramo e instala no IsiX desta máquina (o IsiX precisa estar fechado).
fechar_isix() { pkill -f "IsiX DICOM Viewer.app/Contents/MacOS/" 2>/dev/null; for i in $(seq 1 20); do pgrep -f "IsiX DICOM Viewer.app/Contents/MacOS/" >/dev/null || return 0; sleep 0.5; done; pkill -9 -f "IsiX DICOM Viewer.app/Contents/MacOS/"; sleep 1; }
compilar() {
  local t=$SECONDS
  for d in NeuroLaudo Config script; do rsync -a --delete "$RUNNER_TEMP/passos/codigo/$d" "$RAIZ/plugin/"; done
  local B="$RAIZ/plugin/build/Products/Release/NeuroLaudo.isixplugin"
  rm -rf "$B"
  ( cd "$RAIZ/plugin" && script/build.sh --configuration Release --arch arm64 2>&1 | tail -40 )
  [ -d "$B" ] || { echo "NÃO COMPILOU ($((SECONDS - t)) s)"; return 1; }
  fechar_isix
  rm -rf "$HOME/Library/Application Support/IsiX/Plugins/NeuroLaudo.isixplugin"
  ditto "$B" "$HOME/Library/Application Support/IsiX/Plugins/NeuroLaudo.isixplugin"
  echo "compilado e instalado em $((SECONDS - t)) s"
}
# Corrige um auxiliar: sem o segundo argumento, sobrava uma chave no AppleScript.
teclar() { local com=""; [ -n "$2" ] && com=" using {$2}"; /usr/bin/osascript -e "tell application \"System Events\" to keystroke \"$1\"$com" 2>&1 || true; }
# Tecla com modificador pelo código (124 seta para a direita, 123 para a esquerda): sete 124 "command down".
sete() { /usr/bin/osascript -e "tell application \"System Events\" to key code $1 using {$2}" 2>&1 || true; }
# Compila, reabre o IsiX e espera a lista de exames.
renovar() { compilar 2>&1 | grep -E "error:|warning:|compilado|COMPILOU" | sort | uniq | sed "s|$RAIZ/plugin/NeuroLaudo/Sources/||" | head -30; bash "$RUNNER_TEMP/abrir.sh"; sleep 7; frente; }
# Abre um exame da lista pelo duplo clique na linha de altura $1 e espera as janelas pararem de aparecer.
imagens() { rato janelas | grep -c "| camada 0 | [0-9]*,\(104\|[2-9][0-9][0-9]\) \([2-9][0-9][0-9]\|1[0-9][0-9][0-9]\)x"; }
exame() { local a=0 b=0 i; for t in 1 2; do rato duplo @300,$1; for i in 1 2 3 4 5 6; do sleep 0.7; a=$(imagens); [ "$a" -gt 0 ] && [ "$a" = "$b" ] && break 2; b=$a; done; done; sleep 0.8; echo "janelas de imagem: $(imagens)"; }
meio() { rato clique @$1,$2; sleep 0.3; for i in $(seq 1 ${3:-19}); do rato tecla 124; done; sleep 0.5; }
# Fecha todas as janelas de imagem (saindo da tela cheia, se for o caso) e espera sumirem.
fechar() { frente; rato janelas | grep -q "^myWindow" && { rato clique @600,600; sleep 0.2; sete 53 ""; sleep 0.8; }; fechar_tudo >/dev/null; local i; for i in 1 2 3 4 5 6 7 8; do [ "$(imagens)" = 0 ] && return 0; sleep 0.4; done; echo "ainda há $(imagens) janelas"; }
# Abre um exame pelo número de acesso (PL03261229) por link e espera as janelas pararem de aparecer.
abrir() { local a=0 b=-1 i; open "isix://?methodName=DisplayStudy&AccessionNumber=$1"; for i in $(seq 1 14); do sleep 0.7; a=$(imagens); [ "$a" -gt ${2:-1} ] && [ "$a" = "$b" ] && break; b=$a; done; echo "$1: $(imagens) janelas em $i voltas"; }
# O IsiX reabre um exame com as janelas de quando ele foi fechado; para testar a primeira abertura, isso fica desligado.
renovar() { compilar 2>&1 | grep -E "error:|warning:|compilado|COMPILOU" | sort | uniq | sed "s|$RAIZ/plugin/NeuroLaudo/Sources/||" | head -30; defaults write "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/Info.plist")" automaticWorkspaceLoad -bool NO; bash "$RUNNER_TEMP/abrir.sh"; sleep 7; frente; }
