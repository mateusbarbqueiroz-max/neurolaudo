source "$RUNNER_TEMP/passos/compilar.sh"; renovar
L="$RUNNER_TEMP/fluxo.txt"; : > "$L"; pkill -f "log stream" ; log stream --style compact --predicate 'subsystem == "app.neurolaudo.isixplugin"' > "$L" 2>/dev/null & 
sleep 1.5
ms() { python3 -c 'import time; print(int(time.time()*1000))'; }
seg() { python3 -c "print(f'{($2-$1)/1000:.1f}')"; }
# Espera uma linha nova do registro com um destes textos; devolve o instante dela, em segundos do dia, ou "-".
linha() { local i; for i in $(seq 1 ${3:-60}); do local a=$(tail -n +$(( $2 + 1 )) "$L" | grep -m1 -E "$1"); [ -n "$a" ] && { echo "$a"; return 0; }; sleep 0.15; done; return 1; }
ate() { local r; if r=$(linha "$1" $2 $3); then echo $r | cut -c12-23 | awk -F: '{printf "%.1f", $1*3600+$2*60+$3}'; else echo -; fi; }
agora() { python3 -c "import datetime as d; t=d.datetime.now(); print(f'{t.hour*3600+t.minute*60+t.second+t.microsecond/1e6:.1f}')"; }
dif() { [ "$2" = - ] && echo "sem" || python3 -c "print(f'{$2-$1:.1f}')"; }
n() { wc -l < "$L" | tr -d ' '; }
memoria() { ps axo rss,comm | grep "IsiX DICOM Viewer$" | awk '{print int($1/1024)}'; }
exame() {
  local a=$(n) t=$(agora) abre par fim tec r=1; rato tecla 36; abre=$(dif $t $(ate "protocolo protocolo-" $a 70)); sleep 0.4; local j=$(imagens)
  frente; printf nada | pbcopy; a=$(n); teclar n; sleep 0.12; teclar t; linha "comando tecnica" $a 30 >/dev/null; sleep 0.25; tec=$(pbpaste | tr '\n' ' ' | cut -c1-70)
  a=$(n); t=$(agora); teclar u; par=$(ate "comparação: mesmo nível|PACS: |comparação: sem" $a 34); par=$(dif $t $par); sleep 0.6; [ -n "$2" ] && foto $2; teclar u; sleep 1.6; local v=$(imagens)
  a=$(n); t=$(agora); teclar n; sleep 0.12; teclar x; fim=$(ate "exame concluído" $a 10); [ "$fim" = - ] && { r=2; teclar n; sleep 0.12; teclar x; fim=$(ate "exame concluído" $a 20); }; sleep 0.7
  echo "$1 | abriu ${j} em ${abre} s | U ${par} s, volta ${v} | concluiu ${r}x em $(dif $t $fim) s, restam $(imagens) | $(memoria) MB | $tec"
}
menu "Arquivo|File" "Mostrar janela do banco de dados|Show Database Window" >/dev/null; sleep 1.2; rato clique @300,382; sleep 0.6
exame 1 e1; foto e2; rato tecla 125; sleep 0.4; exame 2; sleep 0.5; foto e3
( kill %1; wait ) 2>/dev/null
log show --last 1m --style compact --predicate 'subsystem == "app.neurolaudo.isixplugin"' 2>/dev/null | cut -c12-24,81-190 | tail -14
