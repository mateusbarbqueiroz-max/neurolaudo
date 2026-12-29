# Neste Mac (Intel virtual) tudo é umas quatro vezes mais lento: `abrir` espera o registro do complemento e as janelas pararem.
cat >> "$RAIZ/mac/teste/passos.sh" <<'FIM'
abrir() {
  local a=0 b=-1 i t0=$SECONDS; open "isix://?methodName=DisplayStudy&AccessionNumber=$1"
  for i in $(seq 1 45); do sleep 1; a=$(imagens); [ "$a" -gt "${2:-1}" ] && [ "$a" = "$b" ] && break; b=$a; done
  sleep 1.5; echo "$1: $(imagens) janelas em $((SECONDS - t0)) s"
}
FIM
type abrir | head -3; bash -c "source '$RAIZ/mac/teste/ui.sh'; source '$RAIZ/mac/teste/passos.sh'; type abrir | head -4"
