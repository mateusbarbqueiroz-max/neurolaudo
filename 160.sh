sed -n 39,43p "$RAIZ/mac/teste/passos.sh"; sed -n 70,73p "$RAIZ/mac/teste/passos.sh"
# mede ACC JANELAS: do pedido até a 1ª janela e até todas; confere pela hora do registro.
mede() {
  fechar; sleep 2; local a b c n t0; t0=$(agora); a=$(python3 -c 'import time; print(time.time())')
  open "isix://?methodName=DisplayStudy&AccessionNumber=$1" 2>/dev/null
  b=""; for i in $(seq 1 200); do n=$(imagens); [ -z "$b" ] && [ "$n" -ge 1 ] && b=$(python3 -c 'import time; print(time.time())'); [ "$n" -ge "$2" ] && break; sleep 0.1; done
  c=$(python3 -c 'import time; print(time.time())')
  python3 -c "print('$1 às $t0: 1a janela %.1f s, $2 janelas %.1f s' % (${b:-0}-$a, $c-$a))"
}
mede PL12261229 7; mede PL12261229 7; mede PL11261229 2; mede PL11261229 2; mede PL05261229 7
diario 3m 14 | grep protocolo
