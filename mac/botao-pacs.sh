#!/bin/bash
# Escolhe qual programa o botão "OsiriX" do PACS abre.
#
#   bash botao-pacs.sh ver      mostra o programa ligado hoje aos links osirix://
#   bash botao-pacs.sh isix     passa os links osirix:// para o IsiX DICOM Viewer
#   bash botao-pacs.sh osirix   devolve os links osirix:// ao OsiriX MD
#
# O botão do PACS é um link que começa com osirix://. O OsiriX MD e o IsiX se
# registram para esse tipo de link; o macOS entrega a um deles. Este script só
# troca essa escolha: não apaga nem altera nenhum dos dois programas.
set -euo pipefail

ISIX_ID="thalesmms.isis.workstation"   # identificador do IsiX publicado no GitHub
ESQUEMA="osirix"

if [[ "$(uname)" != "Darwin" ]]; then
    echo "Este script é para macOS." >&2
    exit 2
fi

programa_atual() {
    /usr/bin/osascript -l JavaScript -e '
        ObjC.import("AppKit");
        var url = $.NSWorkspace.sharedWorkspace.URLForApplicationToOpenURL($.NSURL.URLWithString("osirix://teste"));
        url.isNil() ? "nenhum programa" : url.path.js;'
}

ligar_a() {
    local identificador="$1"
    /usr/bin/osascript -l JavaScript -e '
        function run(argv) {
            ObjC.import("CoreServices");
            ObjC.bindFunction("LSSetDefaultHandlerForURLScheme", ["int", ["id", "id"]]);
            return String($.LSSetDefaultHandlerForURLScheme($(argv[0]), $(argv[1])));
        }' "$ESQUEMA" "$identificador"
}

# passar_para ID: troca e confere. O macOS pode aceitar a troca e continuar entregando os links ao outro programa.
passar_para() {
    local codigo agora atual
    codigo="$(ligar_a "$1")"
    if [[ "$codigo" != "0" ]]; then
        echo "O macOS recusou a troca (código $codigo)." >&2
        exit 1
    fi
    agora="$(programa_atual)"
    atual="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$agora/Contents/Info.plist" 2>/dev/null || true)"
    if [[ "$(printf '%s' "$atual" | tr '[:upper:]' '[:lower:]')" != "$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')" ]]; then
        echo "O macOS aceitou a troca, mas os links osirix:// ainda abrem: $agora" >&2
        echo "Abra uma vez o programa que você quer, feche-o e rode este comando de novo." >&2
        exit 1
    fi
    echo "Pronto. Os links osirix:// abrem agora: $agora"
}

case "${1:-ver}" in
    ver)
        echo "Os links osirix:// abrem hoje: $(programa_atual)"
        ;;
    isix)
        if ! /usr/bin/osascript -e "id of app id \"$ISIX_ID\"" >/dev/null 2>&1; then
            echo "Não encontrei o IsiX DICOM Viewer instalado. Instale-o e abra uma vez antes." >&2
            exit 1
        fi
        passar_para "$ISIX_ID"
        ;;
    osirix)
        if ! OSIRIX_ID="$(/usr/bin/osascript -e 'id of app "OsiriX MD"' 2>/dev/null)"; then
            echo "Não encontrei o OsiriX MD instalado." >&2
            exit 1
        fi
        passar_para "$OSIRIX_ID"
        ;;
    *)
        echo "Uso: botao-pacs.sh ver | isix | osirix" >&2
        exit 2
        ;;
esac
