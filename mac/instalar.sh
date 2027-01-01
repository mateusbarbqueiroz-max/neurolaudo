#!/bin/bash
# Instala (ou atualiza) o complemento NeuroLaudo no IsiX DICOM Viewer.
#
# Baixa a última compilação publicada no GitHub e a coloca na pasta de
# complementos do IsiX, só para o usuário atual. Não altera o IsiX nem o OsiriX.
set -euo pipefail

REPOSITORIO="${NEUROLAUDO_REPOSITORIO:-mateusbarbqueiroz-max/neurolaudo}"
URL="https://github.com/$REPOSITORIO/releases/latest/download/NeuroLaudo.isixplugin.zip"
DESTINO="$HOME/Library/Application Support/IsiX/Plugins"
NOME="NeuroLaudo.isixplugin"

if [[ "$(uname)" != "Darwin" ]]; then
    echo "Este instalador é para macOS." >&2
    exit 2
fi

if pgrep -f "IsiX DICOM Viewer.app/Contents/MacOS/" >/dev/null 2>&1; then
    echo "Feche o IsiX DICOM Viewer e rode este comando de novo." >&2
    exit 1
fi

# O complemento usa recursos que só existem do IsiX 6.1.9 em diante; em um mais antigo ele não abriria.
MINIMA="6.1.9"
APP_ISIX="${ISIX_APP:-}"
if [[ -z "$APP_ISIX" ]]; then
    for pasta in "/Applications" "$HOME/Applications"; do
        if [[ -d "$pasta/IsiX DICOM Viewer.app" ]]; then APP_ISIX="$pasta/IsiX DICOM Viewer.app"; break; fi
    done
fi
INSTALADA=""
if [[ -n "$APP_ISIX" ]]; then
    INSTALADA="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP_ISIX/Contents/Info.plist" 2>/dev/null || true)"
fi
if [[ -z "$INSTALADA" ]]; then
    echo "Aviso: não encontrei o IsiX na pasta Aplicativos. O NeuroLaudo precisa do IsiX $MINIMA ou mais novo."
elif [[ "$(printf '%s\n%s\n' "$MINIMA" "$INSTALADA" | sort -t. -k1,1n -k2,2n -k3,3n | head -1)" != "$MINIMA" ]]; then
    echo "O seu IsiX é o $INSTALADA, e esta versão do NeuroLaudo precisa do $MINIMA ou mais novo." >&2
    echo "Atualize o IsiX e rode este comando de novo. Nada foi mudado." >&2
    exit 1
fi

TEMP="$(mktemp -d)"
trap 'rm -rf "$TEMP"' EXIT

echo "Baixando o NeuroLaudo..."
if ! curl -fsSL "$URL" -o "$TEMP/complemento.zip"; then
    echo "Não consegui baixar de $URL." >&2
    echo "Confira a internet e rode de novo. Nada foi mudado." >&2
    exit 1
fi

ditto -x -k "$TEMP/complemento.zip" "$TEMP/aberto"
if [[ ! -d "$TEMP/aberto/$NOME" ]]; then
    echo "O arquivo baixado não contém $NOME." >&2
    exit 1
fi

# O IsiX só carrega complementos com a assinatura intacta.
if ! codesign --verify --deep --strict "$TEMP/aberto/$NOME" 2>/dev/null; then
    echo "A assinatura do complemento baixado não confere; nada foi instalado." >&2
    exit 1
fi

# A versão é a data em que foi publicada: 2027.1.1 é a de 1º de janeiro de 2027. Duas do mesmo dia diferem no número da compilação.
# Sem o arquivo, o PlistBuddy não dá erro: responde "File Doesn't Exist, Will Create".
ler() {
    [[ -f "$DESTINO/$NOME/Contents/Info.plist" ]] || return 0
    /usr/libexec/PlistBuddy -c "Print :$1" "$DESTINO/$NOME/Contents/Info.plist" 2>/dev/null || true
}
ANTES="$(ler CFBundleShortVersionString)"
NUMERO_ANTES="$(ler CFBundleVersion)"

# Copia ao lado e só então troca: interrompido no meio, o que estava instalado continua inteiro.
rm -rf "$DESTINO/$NOME.novo"
if ! mkdir -p "$DESTINO" || ! ditto "$TEMP/aberto/$NOME" "$DESTINO/$NOME.novo"; then
    rm -rf "$DESTINO/$NOME.novo"
    echo "Não consegui copiar para $DESTINO. Confira o espaço em disco e rode de novo. Nada foi mudado." >&2
    exit 1
fi
rm -rf "$DESTINO/$NOME.anterior"
[[ ! -d "$DESTINO/$NOME" ]] || mv "$DESTINO/$NOME" "$DESTINO/$NOME.anterior"
mv "$DESTINO/$NOME.novo" "$DESTINO/$NOME"
rm -rf "$DESTINO/$NOME.anterior"

VERSAO="$(ler CFBundleShortVersionString)"
if [[ -z "$ANTES" ]]; then
    FEITO="NeuroLaudo $VERSAO instalado."
elif [[ "$ANTES" != "$VERSAO" ]]; then
    FEITO="NeuroLaudo atualizado: era o $ANTES, agora é o $VERSAO."
elif [[ "$NUMERO_ANTES" != "$(ler CFBundleVersion)" ]]; then
    FEITO="NeuroLaudo $VERSAO atualizado: saiu outro no mesmo dia, mais novo que o seu."
else
    FEITO="NeuroLaudo $VERSAO instalado de novo: você já tinha esta versão, a mais nova."
fi
if [[ -n "$INSTALADA" ]]; then
    echo "$FEITO Abra o IsiX DICOM Viewer."
else
    echo "$FEITO Agora ponha o IsiX na pasta Aplicativos (guia, Passo 1) e abra-o."
fi
echo "Para conferir: menu Plug-ins > Gerenciador de plug-ins deve listar o NeuroLaudo. Ajuda: Plug-ins > Outros > NeuroLaudo: ajuda."
