# Comandos para os passos da mesa de leitura (.github/workflows/mesa.yml), além dos de ui.sh. Tela de 1920 x 1080.

PROCESSO="IsiX DICOM Viewer.app/Contents/MacOS/"
fechar_isix() { pkill -f "$PROCESSO" 2>/dev/null; for i in $(seq 1 20); do pgrep -f "$PROCESSO" >/dev/null || return 0; sleep 0.5; done; pkill -9 -f "$PROCESSO"; sleep 1; }

# Abre o IsiX em português, com um banco de dados só do teste, o PACS de teste na lista de servidores e os links ligados.
# `abrir_isix pref`: os servidores são os das preferências do IsiX (o que `conferir-pacs.sh copiar` ou `busca_automatica` puseram).
# LIMPEZA=YES: com a limpeza automática por espaço livre, e um limite que nenhum disco alcança.
# Não usar -hideListenerError YES: o IsiX entra em "modo servidor" e esconde a lista de exames ao abrir.
abrir_isix() {
  local EXE i id servidores=()
  id="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/Info.plist")"
  EXE="$APP/Contents/MacOS/$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$APP/Contents/Info.plist")"
  [ "${1:-}" = pref ] || servidores=(-AETITLE ISIXTESTE -AEPORT 11113
    -SERVERS '({Activated = 1; AETitle = PACSFALSO; Address = "127.0.0.1"; Port = 11112; Description = "PACS de teste"; QR = 1; Send = 1; retrieveMode = 0; TransferSyntax = 0;})')
  # O IsiX reabre um exame com as janelas de quando ele foi fechado; para ver a primeira abertura, isso fica desligado.
  defaults write "$id" automaticWorkspaceLoad -bool NO
  # Com LIMPEZA=YES, a limpeza automática do disco quer 99 % livres, o que ela nunca alcança. Não serve como opção de abertura: o macOS
  # ignora um valor que começa com um traço.
  [ "${LIMPEZA:-NO}" = NO ] || defaults write "$id" AUTOCLEANINGSPACESIZE -int -99
  nohup "$EXE" -moveToApplicationsFolderAlertSuppress YES -AppleLanguages '(pt-BR)' -AppleLocale pt_BR \
    -DATABASELOCATION 1 -DATABASELOCATIONURL "$BANCO" -DEFAULT_DATABASELOCATION 1 -DEFAULT_DATABASELOCATIONURL "$BANCO" \
    -AUTOCLEANINGSPACE "${LIMPEZA:-NO}" -AUTOCLEANINGDATE NO -AUTOROUTINGACTIVATED NO -STORESCP YES ${servidores[@]+"${servidores[@]}"} \
    -publishDICOMBonjour NO -searchDICOMBonjour NO -checkForUpdatesPlugins NO -CheckHorosUpdates NO -LinkSchemeSupport YES -httpXMLRPCServer NO \
    > "$RUNNER_TEMP/isix-saida.txt" 2>&1 &
  for i in $(seq 1 40); do sleep 0.7; rato janelas | grep -q "^banco DB" && break; done
  sleep 1; frente
}

# A busca automática do próprio IsiX, no PACS de teste: busca_automatica SEGUNDOS (0 desliga). Traz RM e TC e um exame anterior de cada
# paciente. Usar com o IsiX fechado e abrir com `abrir_isix pref`. Em `restartAutoQueryAndRetrieve` está a diferença entre ela recomeçar
# quando o IsiX abre ou só quando a janela dela for aberta (Ajustes… > Locais > Reiniciar as configurações de consulta…).
busca_automatica() {
  local f="$RUNNER_TEMP/preferencias.plist" id; id="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/Info.plist")"
  defaults export "$id" "$f"
  python3 - "$f" "$1" <<'PY'
import plistlib, sys
f, s = sys.argv[1], int(sys.argv[2])
with open(f, "rb") as entrada:
    d = plistlib.load(entrada)
d["savedAutoDICOMQuerySettingsArray"] = [{
    "instanceName": "Exames de hoje", "DICOMNodes": ["127.0.0.1:11112"], "DICOMNodesAETitle": ["PACSFALSO"], "dateFilterMatrix": 0,
    "birthdateFilterMatrix": 0, "PatientModeMatrix": 0, "modalityStrings": ["MR", "CT"], "autoRefreshQueryResults": -s, "autoRetrieving": True,
    "NumberOfPreviousStudyToRetrieve": 1, "retrieveSameModality": True, "retrieveSameDescription": False}] if s else []
d["SERVERS"] = [{"Activated": True, "AETitle": "PACSFALSO", "Address": "127.0.0.1", "Port": "11112", "Description": "PACS de teste", "QR": True,
                 "Send": True, "retrieveMode": 0, "TransferSyntax": 0}]
d["AETITLE"], d["AEPORT"], d["restartAutoQueryAndRetrieve"] = "ISIXTESTE", "11113", bool(s)
with open(f, "wb") as saida:
    plistlib.dump(d, saida)
PY
  defaults import "$id" "$f"
}

# Compila o complemento que veio com o passo (CODIGO=1 em mesa.sh), instala e reabre o IsiX. Cerca de 30 s.
renovar() {
  local t=$SECONDS d B="$RAIZ/plugin/build/Products/Release/NeuroLaudo.isixplugin"
  for d in NeuroLaudo Config script; do rsync -a --delete "$RUNNER_TEMP/passos/codigo/$d" "$RAIZ/plugin/"; done
  rm -rf "$B"
  ( cd "$RAIZ/plugin" && script/build.sh --configuration Release --arch "$(uname -m)" 2>&1 ) | grep -E "error:|warning:" | sort -u \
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
# As janelas de imagem, com o lugar e o tamanho; quantas delas cobrem outra (lê a saída de `lugares`).
lugares() { rato janelas | grep "| camada 0 |" | grep -v "^ |\|^myWindow\|^[^|]* DB |\|^NeuroLaudo" | sort; }
cobertas() {
  awk -F ' [|] ' '
    { split($3, p, /[, x]/); n++; x[n] = p[1]; y[n] = p[2]; l[n] = p[3]; a[n] = p[4] }
    END {
      for (i = 1; i < n; i++) for (j = i + 1; j <= n; j++)
        if (x[i] + 8 < x[j] + l[j] && x[j] + 8 < x[i] + l[i] && y[i] + 8 < y[j] + a[j] && y[j] + 8 < y[i] + a[i]) c++
      print c + 0
    }'
}
# Abre um exame de make_worklist.py pelo número de acesso (PL03261229), por link, e espera as janelas pararem de aparecer.
# abrir PL03261229 6: só para de esperar com mais de 6 janelas (ou em 30 s). No Mac Intel virtual uma RM leva 20 s.
abrir() {
  local a=0 b=-1 i t0=$SECONDS; open "isix://?methodName=DisplayStudy&AccessionNumber=$1"
  while [ $((SECONDS - t0)) -lt 30 ]; do sleep 0.7; a=$(imagens); [ "$a" -gt "${2:-1}" ] && [ "$a" = "$b" ] && break; b=$a; done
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

# PACS de teste com uma RM de encéfalo de hoje e a anterior, de um paciente novo: pacs P7001 [segundos entre as imagens].
# `link atual` e `link anterior` imitam o botão do PACS do hospital.
pacs() {
  pkill -f fake_pacs.py; rm -rf "$RUNNER_TEMP/pacs"; python "$RAIZ/engine/scripts/make_phantom.py" --rm "$RUNNER_TEMP/pacs" >/dev/null 2>&1
  python - "$RUNNER_TEMP/pacs" "$1" <<'PY'
import pathlib, sys, pydicom
for f in pathlib.Path(sys.argv[1]).rglob("*.dcm"):
    d = pydicom.dcmread(f); d.PatientID = sys.argv[2]; d.PatientName = "FANTOMA^" + sys.argv[2]; d.save_as(f)
PY
  nohup python "$RAIZ/engine/scripts/fake_pacs.py" "$RUNNER_TEMP/pacs" --ae PACSFALSO --porta 11112 --pausa "${2:-0.05}" \
    --destino ISIXTESTE=127.0.0.1:11113 > "$RUNNER_TEMP/pacs.txt" 2>&1 &
  sleep 3
}
link() {
  local uid; uid=$(python -c "import glob, pydicom; print(pydicom.dcmread(sorted(glob.glob('$RUNNER_TEMP/pacs/$1/01/*.dcm'))[0]).StudyInstanceUID)")
  open "osirix://?methodName='Retrieve'&retrieveOnlyIfNeeded='yes'&ServerName='PACSFALSO'&filterKey='StudyInstanceUID'&filterValue='$uid'&then=Open"
}

# Motor de volumetria de mentira, que demora N segundos (motor [N]), e o T1 volumétrico do fantoma para medir. Uns 60 s na primeira vez.
motor() {
  local M="$HOME/Library/Application Support/NeuroLaudo/motor"
  [ -x "$M/venv/bin/neurolaudo-pronto" ] || { python -m venv "$M/venv" && "$M/venv/bin/python" -m pip install --quiet "$RAIZ/engine" \
    && ln -sf python "$M/venv/bin/neurolaudo-pronto"; }
  python "$RAIZ/engine/tests/fakes/make_fake_engine.py" "$M"
  { echo "import time; time.sleep(${1:-20})"; cat "$RAIZ/engine/tests/fakes/fake_synthseg.py"; } > "$M/freesurfer/bin/mri_synthseg"
  [ -d "$RUNNER_TEMP/t1" ] || { python "$RAIZ/engine/scripts/make_phantom.py" --t1 "$RUNNER_TEMP/t1" >/dev/null; open -a "$APP" "$RUNNER_TEMP/t1"; sleep 4; clicar_isix "Copiar links"; sleep 6; }
}
# O programa que está com o teclado agora.
foco() { /usr/bin/osascript -e 'tell application "System Events" to get name of first process whose frontmost is true'; }

# Lê N exames seguidos só pelo teclado, a partir da linha da lista na altura Y (plantao Y N): Enter, N T, U, U, N X. O NeuroLaudo
# deixa marcado o próximo por laudar.
# Mostra os tempos, as janelas que sobraram e a memória do IsiX. Uns 11 s por exame: até 8 por passo.
plantao() {
  local i a t abre par fim r ouvinte fluxo="$RUNNER_TEMP/fluxo.txt"
  segundo() { python3 -c "import datetime as d; t = d.datetime.now(); print(f'{t.hour * 3600 + t.minute * 60 + t.second + t.microsecond / 1e6:.1f}')"; }
  linhas() { wc -l < "$fluxo" | tr -d ' '; }
  # Quantos segundos depois do instante $1 saiu no registro, da linha $2 em diante, algo que case com $3.
  depois() {
    local j l; for j in $(seq 1 "${4:-60}"); do
      l=$(tail -n +$(($2 + 1)) "$fluxo" | grep -m1 -E "$3") && { echo "$l" | cut -c12-23 | awk -F: -v t="$1" '{printf "%.1f", $1 * 3600 + $2 * 60 + $3 - t}'; return 0; }
      sleep 0.15
    done; echo "sem"; return 1
  }
  : > "$fluxo"; log stream --style compact --predicate 'subsystem == "app.neurolaudo.isixplugin"' > "$fluxo" 2>/dev/null & ouvinte=$!
  frente; fechar; menu "Arquivo|File" "Mostrar janela do banco de dados|Show Database Window" >/dev/null; sleep 1.5; rato clique @300,$1; sleep 0.6
  for i in $(seq 1 "$2"); do
    a=$(linhas); t=$(segundo); rato tecla 36; abre=$(depois $t $a "protocolo protocolo-" 70); sleep 0.4
    frente; a=$(linhas); teclar n; sleep 0.12; teclar t; depois 0 $a "comando tecnica" 30 >/dev/null; sleep 0.25
    a=$(linhas); t=$(segundo); teclar u; par=$(depois $t $a "comparação: mesmo nível|no PACS: " 34); sleep 0.6; teclar u; sleep 1.6
    a=$(linhas); t=$(segundo); r=1; teclar n; sleep 0.12; teclar x
    fim=$(depois $t $a "exame concluído" 10) || { r=2; teclar n; sleep 0.12; teclar x; fim=$(depois $t $a "exame concluído" 20); }; sleep 0.7
    echo "$i: abriu em $abre s, U em $par s, concluiu em $fim s (${r}x), restam $(imagens) janelas, $(ps axo rss,comm | awk '/IsiX DICOM Viewer$/ {print int($1 / 1024)}') MB: $(pbpaste | tr '\n' ' ' | cut -c1-60)"
    sleep 0.4
  done
  kill $ouvinte; wait $ouvinte 2>/dev/null
}

# Primeira vez: aceita os avisos do macOS e põe no IsiX os exames sintéticos.
preparar() {
  local r; for r in 1920x1080 1680x1050 1600x900; do rato resolucao $r | grep -q "troca: 0" && { echo "tela: $r"; break; }; done
  defaults write com.apple.dock autohide -bool true; killall Dock
  sem_icones
  abrir_isix; permitir; sleep 1; frente
  open -a "$APP" "$EXAMES"/*/; sleep 4; clicar_isix "Copiar links"; sleep 14; permitir
  fechar; menu "Arquivo|File" "Mostrar janela do banco de dados|Show Database Window" >/dev/null; sleep 2; foto lista
}

# Um Mac recém-tirado da caixa, em português, sem o IsiX e sem o NeuroLaudo (mesa.yml -f limpo=sim): eles vêm pelos comandos do guia.
preparar_limpo() {
  local r; for r in 1920x1080 1680x1050 1600x900; do rato resolucao $r | grep -q "troca: 0" && { echo "tela: $r"; break; }; done
  defaults write com.apple.dock autohide -bool true; killall Dock
  defaults write NSGlobalDomain AppleLanguages -array pt-BR en-US; defaults write NSGlobalDomain AppleLocale -string pt_BR
  sw_vers; sysctl -n machdep.cpu.brand_string hw.memsize; ls /Applications | head -40; foto inicio
}

# O comando número N do guia, exatamente como está escrito (os blocos ```bash de docs/GUIA-INSTALACAO.md, na ordem); «guia» mostra a lista.
guia() {
  python3 - "$GITHUB_WORKSPACE/docs/GUIA-INSTALACAO.md" "${1:-}" <<'EOF'
import re, sys
blocos = re.findall(r"^```bash\n(.*?)^```", open(sys.argv[1], encoding="utf-8").read(), re.S | re.M)
print(blocos[int(sys.argv[2]) - 1] if sys.argv[2] else "\n".join(f"{n}  {b.strip()[:150]}" for n, b in enumerate(blocos, 1)))
EOF
}
# Cola o comando N do guia no Terminal de verdade e espera ele acabar (no máximo T s); mostra o que o Terminal escreveu.
no_terminal() {
  local i t="${2:-60}" f="$RUNNER_TEMP/terminal.txt"; rm -f "$f" "$f.fim"
  { echo "#!/bin/zsh"; echo "exec > >(tee '$f') 2>&1"; guia "$1"; echo "echo \"(código \$?)\"; touch '$f.fim'"; } > "$RUNNER_TEMP/guia-$1.command"
  chmod +x "$RUNNER_TEMP/guia-$1.command"; open -a Terminal "$RUNNER_TEMP/guia-$1.command"
  for i in $(seq 1 "$t"); do [ -f "$f.fim" ] && break; sleep 1; done; sleep 1; echo "== guia, comando $1 (${i} s)"; cat "$f"
}
