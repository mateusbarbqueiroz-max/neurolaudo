#!/bin/bash
# Confere por que o IsiX não alcança o PACS: compara os servidores cadastrados no OsiriX e no IsiX deste Mac e testa a
# ligação com cada um.
#
#   bash conferir-pacs.sh          compara e testa, sem mudar nada; o texto fica também na área de transferência
#   bash conferir-pacs.sh copiar   põe no IsiX os servidores, o AE Title e a porta do OsiriX (com o IsiX fechado)
#   bash conferir-pacs.sh desfazer devolve ao IsiX o que ele tinha antes de «copiar» (com o IsiX fechado)
#
# Lê só as preferências dos dois programas, com o comando `defaults` do macOS. O texto traz endereços do hospital: é para
# colar na conversa com o Claude, e em mais nenhum lugar.
#
# Uso:  bash <(curl -fsSL https://raw.githubusercontent.com/mateusbarbqueiroz-max/neurolaudo/main/mac/conferir-pacs.sh)
set -uo pipefail
ISIX="${ISIX_ID:-thalesmms.isis.workstation}"
[ "$(uname)" = Darwin ] || { echo "Este script é para macOS." >&2; exit 2; }
PASTA="$(mktemp -d)"; trap 'rm -rf "$PASTA"' EXIT

# valor PROGRAMA CHAVE: um valor das preferências exportadas; de uma lista, quantos itens ela tem.
valor() { local v; v="$(plutil -extract "$2" raw -o - "$PASTA/$1.plist" 2>/dev/null)" && printf '%s' "$v"; }
quantos() { valor "$1" SERVERS || printf 0; }
exportar() {
  defaults export "$1" "$PASTA/$2.plist" 2>/dev/null
  # O programa da App Store guarda as preferências na pasta dele.
  local dele="$HOME/Library/Containers/$1/Data/Library/Preferences/$1.plist"
  [ "$(quantos "$2")" != 0 ] || [ ! -f "$dele" ] || cp "$dele" "$PASTA/$2.plist" 2>/dev/null
}
# O nome técnico do OsiriX muda com a versão: vale o primeiro que tem servidores.
OSIRIX=""
while read -r id; do
  exportar "$id" osirix
  if [ "$(quantos osirix)" != 0 ]; then OSIRIX="$id"; break; fi
done < <({ defaults domains | tr ',' '\n' | tr -d ' '; ls "$HOME/Library/Containers" 2>/dev/null; } | grep -i osirix | sort -u)
exportar "$ISIX" isix

item() { valor "$1" "SERVERS.$2.$3"; }
endereco() { echo "$(item "$1" "$2" AETitle)|$(item "$1" "$2" Address)|$(item "$1" "$2" Port)"; }
# O servidor de exemplo com que o IsiX vem de fábrica não é do hospital: fica fora do texto e da conta.
exemplo() { [ "$(endereco "$1" "$2")" = "ISIX|127.0.0.1|4444" ]; }
reais() { local i n=0; for ((i = 0; i < $(quantos "$1"); i++)); do exemplo "$1" "$i" || n=$((n + 1)); done; echo $n; }
# igual I: o servidor do IsiX com o mesmo AE Title, endereço e porta do servidor I do OsiriX.
igual() {
  local j
  for ((j = 0; j < $(quantos isix); j++)); do
    [ "$(endereco isix "$j")" = "$(endereco osirix "$1")" ] && { echo "$j"; return 0; }
  done
  return 1
}
# igual_isix J: o servidor J do IsiX está também no OsiriX, com o mesmo AE Title, endereço e porta.
igual_isix() {
  local i
  for ((i = 0; i < $(quantos osirix); i++)); do [ "$(endereco osirix "$i")" = "$(endereco isix "$1")" ] && return 0; done
  return 1
}
ligacao() {
  local saida
  saida="$(nc -vz -G 5 "$1" "$2" 2>&1)" && { echo "responde"; return; }
  case "$saida" in
    *efused*) echo "NÃO RESPONDE: a máquina existe, mas não atende nesta porta";;
    *"imed out"*|*"in progress"*) echo "NÃO RESPONDE: tempo esgotado";;
    *"o route"*|*nreachable*) echo "NÃO RESPONDE: este Mac não tem caminho até ele";;
    *"nown"*) echo "NÃO RESPONDE: o nome não existe nesta rede";;
    *"is down"*) echo "NÃO RESPONDE: a máquina está desligada ou fora desta rede";;
    *) echo "NÃO RESPONDE";;
  esac
}
# Cada ligação é testada uma vez só, embora os dois programas a tenham.
testar() {
  local guardado="$PASTA/$1_$2"
  [ -f "$guardado" ] || ligacao "$1" "$2" > "$guardado"
  cat "$guardado"
}
# Como o programa se apresenta ao PACS (AETITLE ou AEPORT); sem o valor nas preferências, vale o de fábrica.
apresenta() { valor "$1" "$2" || { [ "$2" = AEPORT ] && echo 11112 || echo "(AE Title de fábrica)"; }; }
listar() {
  local i por marcas n=0
  echo "  Este Mac se apresenta como $(apresenta "$1" AETITLE), porta $(apresenta "$1" AEPORT)."
  [ "$(reais "$1")" != 0 ] || echo "  Nenhum servidor cadastrado."
  for ((i = 0; i < $(quantos "$1"); i++)); do
    exemplo "$1" "$i" && continue
    n=$((n + 1))
    por="$(route -n get "$(item "$1" "$i" Address)" 2>/dev/null | awk '/interface:/{print $2}')"
    case "$por" in utun*|ppp*|ipsec*) por="pela VPN";; "") por="sem rota";; *) por="pela rede comum, $por";; esac
    marcas=""
    case "$(item "$1" "$i" Activated)" in false|0) marcas="$marcas; desligado na lista";; esac
    case "$(item "$1" "$i" TLSEnabled)" in true|1) marcas="$marcas; com criptografia (TLS)";; esac
    echo "  $n. $(item "$1" "$i" Description): AE Title $(item "$1" "$i" AETitle), $(item "$1" "$i" Address) porta $(item "$1" "$i" Port)$marcas"
    echo "     $(testar "$(item "$1" "$i" Address)" "$(item "$1" "$i" Port)") ($por)"
  done
}

# O macOS não pede ao Terminal a permissão de Rede Local, e ao IsiX pede: «responde» aqui não prova que o IsiX alcança.
permissao() {
  echo "  Há servidor respondendo ao Terminal. Se no IsiX ainda falha, abra nele Ajustes… > Locais > Verificar: a linha do"
  echo "  servidor diz o motivo. Se ele está na mesma rede do Mac, sem VPN, ligue o IsiX em Ajustes do Sistema > Privacidade e"
  echo "  Segurança > Rede Local."
}
conclusao() {
  local i j algum="" falta="" nome
  if [ -z "$OSIRIX" ]; then
    echo "  Não há lista de servidores do OsiriX neste Mac: conferi só o IsiX."
    [ "$(reais isix)" != 0 ] || { echo "  Falta cadastrar o servidor do hospital no IsiX (guia, Passo 2, à mão)."; return; }
    for ((i = 0; i < $(quantos isix); i++)); do
      ! exemplo isix "$i" && [ "$(testar "$(item isix "$i" Address)" "$(item isix "$i" Port)")" = responde ] && algum=1
    done
    if [ -n "$algum" ]; then permissao; else echo "  Nenhum servidor do IsiX responde agora. Ligue a VPN e rode de novo."; fi
    return
  fi
  for ((i = 0; i < $(quantos osirix); i++)); do
    nome="$(item osirix "$i" Description)"
    [ "$(testar "$(item osirix "$i" Address)" "$(item osirix "$i" Port)")" = responde ] && algum=1
    if j="$(igual "$i")"; then
      [ "$(item isix "$j" Description)" = "$nome" ] \
        || echo "  «${nome}» se chama «$(item isix "$j" Description)» no IsiX. O botão do PACS procura pelo nome: use o do OsiriX."
    else
      falta=1; echo "  «${nome}» do OsiriX não está no IsiX com o mesmo AE Title, endereço e porta."
    fi
  done
  for i in AETITLE AEPORT; do
    [ "$(apresenta osirix "$i")" = "$(apresenta isix "$i")" ] || { falta=1
      echo "  $([ $i = AETITLE ] && echo "O nome" || echo "A porta") com que o Mac se apresenta é diferente: $(apresenta osirix "$i") no OsiriX, $(apresenta isix "$i") no IsiX. O PACS só entrega a quem ele conhece."; }
  done
  valor osirix AETITLE > /dev/null \
    || echo "  O OsiriX usa o AE Title de fábrica: veja qual é em Preferências > Listener dele e ponha o mesmo no IsiX."
  if [ -z "$algum" ]; then
    echo "  Nenhum servidor do OsiriX responde agora. Confira se a VPN está ligada e se o OsiriX busca neste momento; se ele busca,"
    echo "  a rede do hospital deixa passar só alguns programas, e quem resolve é a informática."
  elif [ -n "$falta" ]; then
    echo "  Para igualar o IsiX ao OsiriX, feche o IsiX e rode este mesmo comando com a palavra copiar no fim."
  else
    echo "  Os dois programas estão iguais. Deixe só um deles aberto: os dois não podem usar a mesma porta ao mesmo tempo."
    permissao
  fi
}

conferir() {
  echo "NeuroLaudo: ligação com o PACS, $(date '+%d/%m/%Y %H:%M')"
  echo; echo "OsiriX${OSIRIX:+ ($OSIRIX)}"; [ -n "$OSIRIX" ] && listar osirix || echo "  Sem servidores."
  echo; echo "IsiX"; listar isix
  echo; echo "O que isto mostra"; conclusao
}

GUARDADAS="$HOME/Library/Application Support/NeuroLaudo"
fechado() { ! pgrep -qf "IsiX DICOM Viewer.app/Contents/MacOS" || { echo "Feche o IsiX e rode de novo: nada foi mudado."; exit 1; }; }
# um PROGRAMA I: o servidor I, como o comando `defaults` o aceita.
um() { plutil -extract "SERVERS.$2" xml1 -o "$PASTA/um.plist" "$PASTA/$1.plist" && sed -n '/^<dict>/,/^<\/dict>/p' "$PASTA/um.plist"; }

copiar() {
  [ -n "$OSIRIX" ] || { echo "Não encontrei a lista de servidores do OsiriX neste Mac: nada foi mudado."; exit 1; }
  fechado
  local i nome nomes="" lista=() antes; antes="$GUARDADAS/preferencias-do-isix-$(date +%Y%m%d-%H%M%S).plist"
  mkdir -p "$GUARDADAS" && defaults export "$ISIX" "$antes" || { echo "Não consegui guardar a cópia de segurança: nada foi mudado."; exit 1; }
  # O link do PACS procura o servidor pelo nome: os do OsiriX tomam o lugar dos de mesmo nome do IsiX; os outros ficam.
  for ((i = 0; i < $(quantos osirix); i++)); do
    nome="$(item osirix "$i" Description)"; nomes="$nomes|${nome}|"; lista+=("$(um osirix "$i")")
    echo "Do OsiriX para o IsiX: ${nome}"
  done
  for ((i = 0; i < $(quantos isix); i++)); do
    nome="$(item isix "$i" Description)"
    case "$nomes" in
      *"|${nome}|"*) igual_isix "$i" || echo "Trocado: ${nome}, que no IsiX era $(item isix "$i" Address) porta $(item isix "$i" Port)";;
      *) lista+=("$(um isix "$i")");;
    esac
  done
  defaults write "$ISIX" SERVERS -array "${lista[@]}" || { echo "Não consegui gravar a lista de servidores no IsiX."; exit 1; }
  for i in AETITLE AEPORT; do
    valor osirix "$i" > /dev/null && defaults write "$ISIX" "$i" -string "$(valor osirix "$i")"
  done
  echo "O IsiX se apresenta agora como $(apresenta osirix AETITLE), porta $(apresenta osirix AEPORT), como o OsiriX. Use um dos dois programas por vez."
  echo "Para desfazer, com o IsiX fechado, rode este mesmo comando com a palavra desfazer no lugar de copiar."
}

# Devolve só o que «copiar» muda; as outras preferências ficam como estão hoje.
desfazer() {
  fechado
  local i antes="" f lista=()
  for f in "$GUARDADAS"/preferencias-do-isix-*.plist; do [ -f "$f" ] && antes="$f"; done
  [ -n "$antes" ] && cp "$antes" "$PASTA/antes.plist" || { echo "Não há o que desfazer: nada foi mudado."; exit 1; }
  for ((i = 0; i < $(quantos antes); i++)); do lista+=("$(um antes "$i")"); done
  if [ ${#lista[@]} -gt 0 ]; then defaults write "$ISIX" SERVERS -array "${lista[@]}"; else defaults delete "$ISIX" SERVERS 2>/dev/null; fi
  for i in AETITLE AEPORT; do
    if valor antes "$i" > /dev/null; then defaults write "$ISIX" "$i" -string "$(valor antes "$i")"; else defaults delete "$ISIX" "$i" 2>/dev/null; fi
  done
  mv "$antes" "$antes.desfeito"
  echo "O IsiX voltou ao que era antes da cópia: $(quantos antes) servidor(es), AE Title $(apresenta antes AETITLE), porta $(apresenta antes AEPORT)."
}

case "${1:-}" in
  copiar) copiar;;
  desfazer) desfazer;;
  "") conferir | tee "$PASTA/texto.txt"; pbcopy < "$PASTA/texto.txt"
      echo; echo "Copiado. Cole na conversa com o Claude, e em mais nenhum lugar: são endereços do hospital.";;
  *) echo "Uso: bash conferir-pacs.sh [copiar | desfazer]" >&2; exit 2;;
esac
