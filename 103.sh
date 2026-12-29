source "$RUNNER_TEMP/passos/compilar.sh"; frente
ms() { python3 -c 'import time; print(int(time.time()*1000))'; }
fica() { local a=-1 b=-2 i; for i in $(seq 1 ${2:-30}); do sleep 0.25; a=$(imagens); [ "$a" $1 ] && [ "$a" = "$b" ] && break; b=$a; done; echo $a; }
seg() { python3 -c "print(f'{($2-$1)/1000:.1f}')"; }
exame() {
  local t0=$(ms) n t1 c t2 v t3 t4 r; rato tecla 36; n=$(fica "-gt 0" 40); sleep 0.6; n=$(fica "-gt 0" 20); t1=$(ms)
  frente; printf x | pbcopy; teclar n; sleep 0.15; teclar t; sleep 0.5; local tec=$(pbpaste | tr '\n' ' ' | cut -c1-90)
  t2=$(ms); teclar u; sleep 1.2; c=$(fica "-gt 0" 12); t3=$(ms); teclar u; sleep 1; v=$(fica "-gt 0" 12)
  t4=$(ms); teclar n; sleep 0.15; teclar x; sleep 0.9; r=1; if [ "$(imagens)" -gt 0 ]; then teclar n; sleep 0.15; teclar x; sleep 0.9; r=2; fi
  echo "$1 | abriu $n em $(seg $t0 $t1) s | U: $c, volta: $v | concluir: $(imagens) restam, ${r}x, $(seg $t4 $(ms)) s | $tec"
}
fechar; menu "Arquivo|File" "Mostrar janela do banco de dados|Show Database Window" >/dev/null; sleep 1.2; rato clique @300,175; sleep 0.6
for i in 1 2 3 4 5 6 7; do exame $i; [ $i = 3 ] && foto y3; rato tecla 125; sleep 0.4; done; foto y7
log show --last 2m --style compact --predicate 'subsystem == "app.neurolaudo.isixplugin"' 2>/dev/null | cut -c12-24,81-190 | grep -v "comando tecnica\|comando comparar\|comando concluir" | tail -40
