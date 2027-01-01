# baixa os exames públicos e guarda as funções
cat > "$RUNNER_TEMP/reais.sh" <<'FIM_FUNCOES'
# Funções para usar o IsiX com exames públicos reais. Só texto: nenhuma captura de tela.
UIDS="$RUNNER_TEMP/uids.tsv"
uid() { awk -F'\t' -v k="$1" '$1==k {print $2}' "$UIDS"; }
# As janelas de imagem na tela: nome da série e lugar.
telas() { rato janelas | awk -F ' [|] ' '$2 == "camada 0" { split($3, p, /[, x]/); if (p[3] >= 140 && p[4] >= 200 && $1 !~ /myWindow| DB$/) print "    [" $1 "] " $3 }' | sort; }
nomes() { telas | sed 's/^ *\[//; s/\] [-0-9, x]*$//' | sort | tr '\n' ';'; }
quantas() { telas | wc -l | tr -d ' '; }
# Espera as janelas pararem de mudar por 4 s seguidos, sem nenhuma ainda carregando (no máximo $1 s).
calma() {
  local a b=x n=0 t0=$SECONDS
  while [ $((SECONDS - t0)) -lt "${1:-60}" ]; do
    sleep 1; a=$(telas); if [ -n "$a" ] && [ "$a" = "$b" ] && ! grep -q "%\]" <<< "$a"; then n=$((n + 1)); [ $n -ge 4 ] && return 0; else n=0; fi; b=$a
  done; echo "    (ainda mudando depois de ${1:-60} s)"
}
# Espera uma linha do registro com este texto, desde a última marca (no máximo $2 s).
ate() { local t0=$SECONDS; while [ $((SECONDS - t0)) -lt "${2:-60}" ]; do novas 40 | grep -qE "$1" && return 0; sleep 1; done; echo "    (não veio: $1)"; return 1; }
abre() {
  local t0=$SECONDS; marca; open "isix://?methodName=DisplayStudy&StudyInstanceUID=$(uid "$1")"
  ate "protocolo |não foi arrumado|recebido aberto" "${2:-60}"; calma 60
  echo "== $1: $(quantas) janelas em $((SECONDS - t0)) s"; telas
}
# As linhas novas do registro do complemento desde a última chamada.
marca() { date '+%Y-%m-%d %H:%M:%S' > "$RUNNER_TEMP/marca"; }
novas() { log show --start "$(cat "$RUNNER_TEMP/marca")" --style compact --predicate 'subsystem == "app.neurolaudo.isixplugin"' 2>/dev/null | grep -v "^Timestamp" | cut -c12-19,81-330 | tail -"${1:-12}" | sed 's/^/    /'; }
# U: com o par na tela, quais séries, o que o complemento diz e o que fica depois de voltar.
par() {
  local antes; antes=$(nomes); marca; frente; teclar u "control down, option down"; ate "comparação: |sem comparação|não deu" 60; calma 60
  echo "-- U: $(quantas) janelas"; telas; novas 6
  [ -n "${1:-}" ] && for i in $(seq 1 "$1"); do marca; sete 124 "command down"; sleep 2; calma 45; echo "-- ⌘→ $i"; telas; novas 4; done
  marca; frente; teclar u "control down, option down"; ate "comando comparar" 30; calma 60
  [ "$(nomes)" = "$antes" ] && echo "-- U de novo: as janelas voltaram iguais" || { echo "-- U de novo: DIFERENTE"; echo "   antes: $antes"; echo "   agora: $(nomes)"; }
  novas 5
}
tecnica() { marca; frente; pbcopy < /dev/null; teclar t "control down, option down"; ate "comando tecnica" 30; sleep 1; echo "-- técnica:"; pbpaste | sed 's/^/    /'; echo; }
memoria() { ps axo rss,comm | awk '/IsiX DICOM Viewer$/ {print "memória do IsiX: " int($1 / 1024) " MB"}'; }
# Como o IsiX dividiu as séries de um exame no banco de dados dele.
banco() {
  local B; B=$(find "$BANCO" -name "Database.sql" | head -1)
  sqlite3 -separator ' ; ' "file:$B?mode=ro" "select s.ZID, s.ZNAME, s.ZSERIESDESCRIPTION, s.ZNUMBEROFIMAGES, s.ZMODALITY from ZSERIES s join ZSTUDY e on s.ZSTUDY = e.Z_PK where e.ZSTUDYINSTANCEUID = '$(uid "$1")' order by 1" 2>&1 | sed 's/^/    /'
}
FIM_FUNCOES
cat > "$RUNNER_TEMP/baixa.py" <<'FIM_BAIXA'
"""baixa.py TSV PASTA: baixa as séries públicas (acervo IDC, S3 aberto) listadas no TSV (exame, s3://balde/uuid/*), uma pasta por exame."""
import concurrent.futures as cf, os, re, sys, time, urllib.request
tsv, out = sys.argv[1], sys.argv[2]
def pega(url, n=4):
    for i in range(n):
        try:
            with urllib.request.urlopen(url, timeout=60) as r: return r.read()
        except Exception as e:
            if i == n - 1: raise
            time.sleep(1 + i)
series = [l.rstrip("\n").split("\t")[:2] for l in open(tsv, encoding="utf-8") if "\ts3://" in l]
def lista(x):
    exame, s3 = x; _, _, balde, uuid = s3.split("/")[:4]; base = f"https://{balde}.s3.amazonaws.com/"
    xml = pega(base + f"?list-type=2&prefix={uuid}/&max-keys=1000").decode()
    return [(base + k, os.path.join(out, exame, uuid[:8], os.path.basename(k))) for k in re.findall(r"<Key>([^<]+\.dcm)</Key>", xml)]
def baixa(x):
    url, alvo = x; os.makedirs(os.path.dirname(alvo), exist_ok=True); b = pega(url)
    with open(alvo, "wb") as f: f.write(b)
    return len(b)
t = time.time()
with cf.ThreadPoolExecutor(int(os.environ.get("LINHAS", 24))) as p:
    alvos = [a for l in p.map(lista, series) for a in l]; print(len(series), "séries,", len(alvos), "arquivos", flush=True)
    total = sum(p.map(baixa, alvos))
print(f"{total/1e6:.0f} MB em {time.time()-t:.0f} s")
FIM_BAIXA
cat > "$RUNNER_TEMP/lista.tsv" <<'FIM_LISTA'
encefalo-ge-4	s3://idc-open-data-two/1c846bd1-d10c-4d6a-9ee4-958e6af35f4a/*
encefalo-ge-4	s3://idc-open-data-two/0c2c6c38-b644-4786-96c9-19487e6df6a2/*
encefalo-ge-4	s3://idc-open-data-two/8711a1f3-2d54-4777-911e-eec706469db4/*
encefalo-ge-4	s3://idc-open-data-two/48433dd3-bdb3-489a-a5e4-43e9d91bc2de/*
encefalo-ge-4	s3://idc-open-data-two/50e52c1c-5e95-4aa0-b12d-c262332d161f/*
encefalo-ge-4	s3://idc-open-data-two/b8c7a532-18cd-42b4-9b71-6c2db05aa267/*
encefalo-ge-4	s3://idc-open-data-two/da1dfacd-dc4b-4a12-b317-3886eea75a5e/*
encefalo-ge-4	s3://idc-open-data-two/247f23b0-0871-491e-b133-7c8a41226968/*
encefalo-ge-4	s3://idc-open-data-two/7b52c67c-ca31-4eae-9cde-b6fe9cd4bc7c/*
encefalo-ge-4	s3://idc-open-data-two/50709237-d03e-4a56-b74f-3d684f8baf69/*
encefalo-ge-4	s3://idc-open-data-two/80a8c9d3-d5e5-472a-aa05-b7df67f5becd/*
encefalo-ge-3	s3://idc-open-data-two/7c389956-5e18-4044-877a-492d8129de1b/*
encefalo-ge-3	s3://idc-open-data-two/1c3f454a-e05d-4922-9030-8ddd432d5e04/*
encefalo-ge-3	s3://idc-open-data-two/1121888c-b8db-4b88-a907-639c79398725/*
encefalo-ge-3	s3://idc-open-data-two/823f2dce-cacb-4e04-806f-48109a09781a/*
encefalo-ge-3	s3://idc-open-data-two/19715f07-2c34-4dc9-89e6-bdb56df8bd8e/*
encefalo-ge-3	s3://idc-open-data-two/89c2cd34-3f84-42c1-822d-d2e82cf09ebd/*
encefalo-ge-3	s3://idc-open-data-two/ebfa0ac2-aac9-4ef3-88d4-e7b7dc8b064a/*
encefalo-ge-3	s3://idc-open-data-two/cf8b40bc-e941-49e8-8cf4-2588758b5686/*
encefalo-ge-3	s3://idc-open-data-two/15ac01e2-5413-4eb7-8b60-b49ba857de27/*
encefalo-ge-3	s3://idc-open-data-two/5d158e29-6968-4992-a58c-d2fbff4559fe/*
encefalo-ge-3	s3://idc-open-data-two/b7ac966c-1cff-4bbf-aeb2-e327191b3845/*
encefalo-ge-3	s3://idc-open-data-two/9e39c989-6642-420e-bf0f-ac203919f408/*
encefalo-ge-2	s3://idc-open-data-two/6b8c604e-ba47-49ed-ac6a-5275465e1d75/*
encefalo-ge-2	s3://idc-open-data-two/b09ce680-0ba2-456f-b623-45aa9f82cc5c/*
encefalo-ge-2	s3://idc-open-data-two/8f6bd5b5-7221-44ba-aafc-404f9b31e0d2/*
encefalo-ge-2	s3://idc-open-data-two/aa9c6fe7-c0c0-4f90-9f65-e787aa32afe7/*
encefalo-ge-2	s3://idc-open-data-two/19b9de5f-3646-41c5-85c3-eb9cbd58b647/*
encefalo-ge-2	s3://idc-open-data-two/6639ceab-63ae-4262-b5ef-b9403206bb59/*
encefalo-ge-2	s3://idc-open-data-two/69450a57-5ba6-4b0d-886c-d776dda602be/*
encefalo-ge-2	s3://idc-open-data-two/611a6697-6ae3-4e93-8122-2b84f015d6b6/*
encefalo-ge-2	s3://idc-open-data-two/924087f5-5146-4519-a551-88550c89b1a1/*
encefalo-ge-2	s3://idc-open-data-two/518ffc2a-b4e8-4e22-b64f-c0727db6abed/*
encefalo-ge-2	s3://idc-open-data-two/9f662c25-6e74-4011-a9c1-0502a2d65190/*
encefalo-philips-1	s3://idc-open-data-two/f4eee2f9-0aad-4c31-8117-180ceb53ab1c/*
encefalo-philips-1	s3://idc-open-data-two/0de2ca88-44f4-4987-92eb-d2c23352b7c2/*
encefalo-philips-1	s3://idc-open-data-two/2916ccc3-aa10-4671-96d9-4ed3d75494c4/*
encefalo-philips-1	s3://idc-open-data-two/432f84ff-ba69-42bb-9311-320bccf6f1d8/*
encefalo-philips-1	s3://idc-open-data-two/4748c240-6984-4cfb-9eaa-48101cd943de/*
encefalo-philips-1	s3://idc-open-data-two/8072b5ee-eabe-4b1f-b859-e71ec4117c44/*
encefalo-philips-1	s3://idc-open-data-two/b9eaa117-d533-47ee-9a07-a7e727d1e89a/*
encefalo-philips-1	s3://idc-open-data-two/b410b6af-c513-4f2f-b55a-4f094bbef9dc/*
encefalo-philips-1	s3://idc-open-data-two/12242532-6a07-4d54-a2d4-4e69e793b164/*
encefalo-philips-1	s3://idc-open-data-two/01472859-69c4-48f9-b77e-87b7e8b91dbd/*
encefalo-philips-1	s3://idc-open-data-two/89eb5731-c5c7-458f-ab19-a4b885366206/*
encefalo-philips-1	s3://idc-open-data-two/6f79692e-033c-4fb0-a4a4-5c2f492c04ca/*
encefalo-philips-1	s3://idc-open-data-two/e2f40c90-9773-416e-b74f-58a00fc37747/*
encefalo-philips-1	s3://idc-open-data-two/6b4049f4-e745-4d85-867f-004f9afac26f/*
encefalo-philips-1	s3://idc-open-data-two/d6b5b0af-899f-4364-98b9-0b5a20d2f35a/*
encefalo-philips-1	s3://idc-open-data-two/a6f0a34d-ab5b-43cb-964e-70f5e89e37bd/*
encefalo-philips-2-1	s3://idc-open-data/a9daab79-8f20-4301-a2d9-4b51dba04e9b/*
encefalo-philips-2-2	s3://idc-open-data/8421041a-f33d-496b-a02d-413e0c8355b4/*
encefalo-philips-2-2	s3://idc-open-data/6ab0b75a-6b1d-45a0-8be8-af60a46b28b7/*
encefalo-philips-2-2	s3://idc-open-data/da04ddd9-3a05-4bc9-94f3-a4f84f913faa/*
encefalo-philips-2-2	s3://idc-open-data/d8c2806c-957a-484f-a508-df11fb70ab42/*
encefalo-philips-2-2	s3://idc-open-data/c41ffb04-aab5-4c47-ad6f-f0d3c6357907/*
encefalo-philips-2-2	s3://idc-open-data/6a2b5ff8-5ba9-449e-8cfb-a6efbbb9c27d/*
encefalo-philips-2-2	s3://idc-open-data/490a3724-44d3-4eba-9c43-87ddf5106d00/*
encefalo-philips-2-2	s3://idc-open-data/d32773ab-941d-445f-bf79-9a88702d4c0a/*
encefalo-philips-2-2	s3://idc-open-data/427bfc90-a9e8-4174-b32f-5504aef32ffe/*
encefalo-philips-2-2	s3://idc-open-data/7f5ee20e-2807-42ba-a6fb-dd165dec46e5/*
encefalo-philips-2-2	s3://idc-open-data/0abdfbed-047e-4deb-892e-997d928dfb13/*
encefalo-philips-2-2	s3://idc-open-data/46162697-1275-4d02-8a1e-b215a2dfd821/*
encefalo-philips-2-2	s3://idc-open-data/6c3713e2-90dc-4ff6-9bdb-330f750565ba/*
toracica-philips-2	s3://idc-open-data/7c3a17ca-0340-4db9-9f0c-a9f589463a2a/*
toracica-philips-2	s3://idc-open-data/e9313522-7906-4f4d-bd39-fa704097e407/*
toracica-philips-2	s3://idc-open-data/80b878ea-531f-4aed-884a-ce2e180ba62d/*
toracica-philips-2	s3://idc-open-data/7fdddf55-8dbe-4205-9262-72d3efef61ca/*
toracica-philips-2	s3://idc-open-data/e1d9287a-810d-41e4-8f72-49d76ce9156a/*
toracica-philips-2	s3://idc-open-data/9a70623c-de3d-4eef-8f36-786cdf5bd3d2/*
toracica-philips-2	s3://idc-open-data/d1780d9c-f2f0-4623-b0cb-182d872e09af/*
toracica-philips-2	s3://idc-open-data/15e26de6-9646-4ef0-bc34-5b32d18c7401/*
toracica-philips-2	s3://idc-open-data/7424f03e-f6dd-403f-9219-b38b0658c14b/*
toracica-philips-2	s3://idc-open-data/0f6f5060-2d4c-4080-83b6-fd3ad5c220ea/*
toracica-philips-1	s3://idc-open-data/cc5c3a41-cbef-4ee6-8669-f710bfb4ded3/*
toracica-philips-1	s3://idc-open-data/9bbedc7c-5dbf-446e-9185-8b2f9369ca57/*
toracica-philips-1	s3://idc-open-data/a3683116-5e9f-4675-bd80-14431e30a2be/*
toracica-philips-1	s3://idc-open-data/90b6be82-1490-4080-9303-c70b64aefd80/*
toracica-philips-1	s3://idc-open-data/64130fdb-3b2d-4288-9ef8-9a384d0e84bc/*
toracica-philips-1	s3://idc-open-data/4c8bb3ff-ae59-456b-874f-023f801f459a/*
cervical-siemens-2	s3://idc-open-data/4ffdc0ab-0ef6-4253-a9c4-2d9facda2052/*
cervical-siemens-2	s3://idc-open-data/292a8dbe-1315-4c0c-9867-16043e06443e/*
cervical-siemens-2	s3://idc-open-data/8b243024-5a36-47a7-a886-dad4819a1332/*
cervical-siemens-2	s3://idc-open-data/40cc4695-bded-457c-8a65-1f6a098747b6/*
cervical-siemens-2	s3://idc-open-data/0761d01d-c273-4ed0-9848-7d578f60123c/*
cervical-siemens-2	s3://idc-open-data/4d8485ff-89a6-45d3-89d7-7e86e4008e4d/*
cervical-siemens-2	s3://idc-open-data/8cf49bbe-c3a2-4546-8cfd-210c49209abe/*
cervical-siemens-2	s3://idc-open-data/b5de31bf-59dc-4c1a-a6a8-d19d7d34665b/*
cervical-siemens-2	s3://idc-open-data/96827e0e-1cba-46cb-9db6-0f4bc9df0390/*
cervical-siemens-1	s3://idc-open-data/d57ac2d0-4b61-414d-905d-1879d4ee8c04/*
cervical-siemens-1	s3://idc-open-data/f0674aa9-0ddf-448a-8a82-904c619946cd/*
cervical-siemens-1	s3://idc-open-data/86871bdb-ed4e-44ea-a6ea-dd5eaeb34693/*
cervical-siemens-1	s3://idc-open-data/ef46cc41-4f08-48ed-8546-0ce555ebf924/*
cervical-siemens-1	s3://idc-open-data/7401448c-e754-496e-b593-de1ee5b84ab7/*
cervical-siemens-1	s3://idc-open-data/850af4d7-8d9b-42af-a4a2-f6c749c5120a/*
cervical-siemens-1	s3://idc-open-data/bddb77c7-1578-43c8-adfb-d9074608ac9a/*
cervical-siemens-1	s3://idc-open-data/3af9c405-6da3-4912-9a74-60f41ec7f711/*
cervical-siemens-1	s3://idc-open-data/76f14e2b-1e5b-45a5-ba24-adb8cc7ff0d7/*
cervical-ge-2	s3://idc-open-data/a70e0867-73d5-4515-8b64-20b743a571e2/*
cervical-ge-2	s3://idc-open-data/929e6272-6712-45c9-bba7-b19e03499435/*
cervical-ge-2	s3://idc-open-data/61ef14df-f196-4ee2-8707-52c946a20f55/*
cervical-ge-2	s3://idc-open-data/1f687847-2149-481e-954f-827a3628769f/*
cervical-ge-2	s3://idc-open-data/fe3a913d-b806-474f-baee-70c54807f961/*
cervical-ge-2	s3://idc-open-data/a5792107-8187-44bb-b50d-a6f4c497e4eb/*
cervical-ge-2	s3://idc-open-data/0537264e-7e33-4399-bcc5-1c391456763b/*
cervical-ge-2	s3://idc-open-data/02c5e8e1-8982-49cd-a004-7f3c52d3066d/*
cervical-ge-2	s3://idc-open-data/d4b0511c-3359-4848-bc03-5f372e3a1cbb/*
cervical-ge-2	s3://idc-open-data/e94aba55-47e4-4c10-adf4-eb5bc572b30d/*
cervical-ge-1	s3://idc-open-data/a84a93b5-e116-400e-8f0f-4a7f2b75a66d/*
cervical-ge-1	s3://idc-open-data/f46ffcff-49a9-41c9-92dd-f8ca63b47347/*
cervical-ge-1	s3://idc-open-data/1f4990e9-641b-450c-b8d7-8305bd39f106/*
cervical-ge-1	s3://idc-open-data/f05e9c45-9bcd-40b1-b750-1e02a8fa31a1/*
cervical-ge-1	s3://idc-open-data/7f46db7c-c393-4e65-bc37-477098b0a2a1/*
cervical-ge-1	s3://idc-open-data/179c43a7-f7e6-4c6f-a12d-0991208ef677/*
cervical-ge-1	s3://idc-open-data/01495169-4dc4-4da6-83c3-ba055b11b6ad/*
cervical-ge-1	s3://idc-open-data/1f6fd13e-dceb-4a87-a06f-4ff056cae6f1/*
cervical-ge-1	s3://idc-open-data/df9d4e94-ca4b-414b-a900-275152a298d5/*
cervical-ge-1	s3://idc-open-data/961fcaf9-d2f0-4862-b4e7-5241a2d6ab82/*
cervical-ge-1	s3://idc-open-data/5da9378e-2935-4e08-8912-1ccdcb55d221/*
lombar-philips-2	s3://idc-open-data/0706cd3e-8e39-4473-8e6d-fbd52c0a1d45/*
lombar-philips-2	s3://idc-open-data/6d59e790-dc57-40cc-9ca2-87314c8f9184/*
lombar-philips-2	s3://idc-open-data/53783581-76a0-4867-902a-8dbaecd6b263/*
lombar-philips-2	s3://idc-open-data/40d94173-e80f-4948-a3cb-86ad79a0fed4/*
lombar-philips-2	s3://idc-open-data/bf1636d0-4ec1-40f6-8720-1c87c3977ad2/*
lombar-philips-2	s3://idc-open-data/a9b41665-aaa6-42c6-b815-be043a1822af/*
lombar-philips-1	s3://idc-open-data/9fc11684-6ebd-42e7-990c-4eae6e2a3076/*
lombar-philips-1	s3://idc-open-data/e9885553-e506-435c-96c5-8992cc11ff96/*
lombar-philips-1	s3://idc-open-data/9b6e1324-e606-42a6-90e1-80186b75e350/*
lombar-philips-1	s3://idc-open-data/00f8406b-dcd0-45fd-994f-399b4a71a602/*
lombar-philips-1	s3://idc-open-data/5e72e0db-4d50-4db6-b827-fb027dbbac83/*
lombar-philips-1	s3://idc-open-data/0a861b3d-0668-4d69-aa87-2111ab4c46e9/*
lombar-hitachi	s3://idc-open-data/cade9644-5cc1-417a-ba27-ac0c32ec3fed/*
lombar-hitachi	s3://idc-open-data/d0aabe8d-7cc1-4fb6-87f1-6dca8aa73391/*
lombar-hitachi	s3://idc-open-data/14c04811-d6f2-4ed8-9436-47da1bb2190a/*
lombar-hitachi	s3://idc-open-data/667a8f80-11e4-4bd8-b7b6-b6b2758ebb75/*
lombar-hitachi	s3://idc-open-data/94871d6a-d481-4329-9a03-471779ea40cd/*
lombar-hitachi	s3://idc-open-data/b8618138-57a1-42a5-aef9-d92c92ff581d/*
lombar-hitachi	s3://idc-open-data/d92726fc-fc90-45be-9474-a700c940a0f3/*
lombar-hitachi	s3://idc-open-data/7c60df41-8217-4da4-b979-11211060caa4/*
lombar-hitachi	s3://idc-open-data/57a11df4-f044-4b94-abe0-6c0ab74b41d5/*
lombar-hitachi	s3://idc-open-data/f09a005f-c235-49e1-8714-27406dc322be/*
lombar-hitachi	s3://idc-open-data/96a92b73-63ec-42fb-9900-2c36d129657b/*
lombar-toshiba	s3://idc-open-data/227ad090-87dd-4992-8279-6dcbf33339ae/*
lombar-toshiba	s3://idc-open-data/d5e43bc1-d731-4174-a985-12c8451eed0b/*
lombar-toshiba	s3://idc-open-data/eed0acb0-f497-4d13-9606-4b02954689de/*
lombar-toshiba	s3://idc-open-data/e78fe28d-55b7-48d1-92f1-29dada921ee6/*
lombar-toshiba	s3://idc-open-data/19ace2ec-3b0d-46ef-9258-52b1c8bdcef2/*
lombar-toshiba	s3://idc-open-data/6e81e7a5-6a28-4527-8461-2f2e02b038ba/*
lombar-toshiba	s3://idc-open-data/93e5f3f8-b274-4cea-9f5f-5b899db1d765/*
encefalo-hitachi	s3://idc-open-data/e01bab21-7e03-4a06-9b1c-044deb193b8c/*
encefalo-hitachi	s3://idc-open-data/f6384333-6033-46f5-889b-14c8f19d602b/*
encefalo-hitachi	s3://idc-open-data/8a82af17-ffb3-49fa-b19b-1198289fcdc1/*
encefalo-hitachi	s3://idc-open-data/e1799be8-77e8-4b47-874d-a65c472d7105/*
encefalo-hitachi	s3://idc-open-data/0534add3-2c6d-4340-aaaa-cba225f0d5ec/*
tc-cranio-toshiba-1-1	s3://idc-open-data/8abdfeb0-8632-433c-a0f9-7ecfc33c6710/*
tc-cranio-toshiba-1-1	s3://idc-open-data/f3ded802-ad81-4a93-907f-6810f12dc51c/*
tc-cranio-toshiba-1-1	s3://idc-open-data/a2b8c6d5-26f6-4016-86e7-a4a97c25af3c/*
tc-cranio-toshiba-1-1	s3://idc-open-data/e4f6f757-a6b8-4a64-a6fe-3f63ba41a9a1/*
tc-cranio-toshiba-1-1	s3://idc-open-data/3cdb5ed2-afeb-4a29-9d51-bcb40ac7edf6/*
tc-cranio-toshiba-1-3	s3://idc-open-data/e0a066ec-e5ef-49da-bddb-f8fbb2005e04/*
tc-cranio-toshiba-1-3	s3://idc-open-data/6e9e4d5d-32b8-4b20-8ac9-4efad981818d/*
tc-cranio-toshiba-1-3	s3://idc-open-data/57124df7-326e-4d4b-8910-6019552369c6/*
tc-cranio-toshiba-1-3	s3://idc-open-data/5e977f5f-029a-4422-9609-e0c54704ff6a/*
tc-cranio-toshiba-2	s3://idc-open-data/3c11c254-79d5-418b-8745-d8911453e05b/*
tc-cranio-toshiba-2	s3://idc-open-data/6097591d-ac2e-42e2-b888-93860f4e50e4/*
tc-cranio-toshiba-2	s3://idc-open-data/0d1c7527-8c80-403e-bddb-23695ad7abad/*
tc-cranio-toshiba-2	s3://idc-open-data/8cf27bb8-c569-4be5-94bc-4df4882e83fe/*
tc-cranio-ge	s3://idc-open-data/b04e627e-edb5-4491-af61-b4a034898b95/*
tc-cranio-ge	s3://idc-open-data/37701808-cb10-496e-88f7-ad0e2f7ed548/*
tc-cranio-ge	s3://idc-open-data/7a41eb11-aa47-4d9f-816d-44fa15b0a99f/*
tc-cranio-ge	s3://idc-open-data/da18b676-349b-444c-b3b8-148b6135a6f0/*
tc-cranio-ge	s3://idc-open-data/20e68c57-fd5f-4915-8f6f-06acb1bddcc0/*
cabeca-pescoco-philips	s3://idc-open-data/d5d9976c-daa5-4909-86b3-aa66e11d0838/*
cabeca-pescoco-philips	s3://idc-open-data/08ecdc84-df4a-4f81-93bd-ea2377ba1b7c/*
cabeca-pescoco-philips	s3://idc-open-data/9397efdb-e4bb-4fc6-b0ff-48197dfcdc9b/*
cabeca-pescoco-philips	s3://idc-open-data/74abb667-d5cb-4ccd-a77d-89f69e8556bc/*
cabeca-pescoco-philips	s3://idc-open-data/46eca919-d14a-4221-9c15-948992e76915/*
cabeca-pescoco-philips	s3://idc-open-data/d9b2fc20-97ff-4482-84dd-fb9eb005bd3c/*
cabeca-pescoco-philips	s3://idc-open-data/8481a115-fe29-4648-a519-81ee9f6caab5/*
cabeca-pescoco-philips	s3://idc-open-data/e71f8bdc-9c7a-46ef-977d-57f9df06587e/*
cabeca-pescoco-philips	s3://idc-open-data/f5a3b9b5-8464-4159-8980-8e2b8102d6fb/*
cabeca-pescoco-philips	s3://idc-open-data/83252650-1227-4526-8a90-d5c743247429/*
cabeca-pescoco-philips	s3://idc-open-data/882dc694-772d-48d0-aa79-7c377ca7c18e/*
cabeca-pescoco-philips	s3://idc-open-data/65274e54-af05-4187-a399-0cde1e80d0da/*
cabeca-pescoco-philips	s3://idc-open-data/daeccf1e-7633-41bf-9aa8-c5e91ee32031/*
cabeca-pescoco-philips	s3://idc-open-data/0f5b4af5-93ee-44f9-a3a9-30bc0e195d1e/*
FIM_LISTA
cat > "$RUNNER_TEMP/uids.tsv" <<'FIM_UIDS'
cabeca-pescoco-philips	1.3.6.1.4.1.14519.5.2.1.324455872079240071225288940819136569477
cervical-ge-1	1.3.6.1.4.1.14519.5.2.1.162929720479690547951940572946272657370
cervical-ge-2	1.3.6.1.4.1.14519.5.2.1.268343364353380411851957839784026713973
cervical-siemens-1	1.3.6.1.4.1.14519.5.2.1.1.30494699489348966005170540216250942766
cervical-siemens-2	1.3.6.1.4.1.14519.5.2.1.1.10881452260026607405218934263567999129
encefalo-ge-2	1.3.6.1.4.1.14519.5.2.1.2857.3159.194699280033352800066453097735
encefalo-ge-3	1.3.6.1.4.1.14519.5.2.1.2857.3159.248988129098957841830122398925
encefalo-ge-4	1.3.6.1.4.1.14519.5.2.1.2857.3159.209383518910016177600514739819
encefalo-hitachi	1.3.6.1.4.1.14519.5.2.1.113911324761950536530802334308164961567
encefalo-philips-1	1.3.6.1.4.1.14519.5.2.1.2857.3159.240240728642615854563329818837
encefalo-philips-2-1	1.3.6.1.4.1.14519.5.2.1.104527721202344904474024073394677516259
encefalo-philips-2-2	1.3.6.1.4.1.14519.5.2.1.338103968867918516454261554697792278140
lombar-hitachi	1.3.6.1.4.1.14519.5.2.1.1.15354527984336754117837701876567691060
lombar-philips-1	1.3.6.1.4.1.14519.5.2.1.266793101008166892952561384759217414185
lombar-philips-2	1.3.6.1.4.1.14519.5.2.1.264615955230832247871238501076973612385
lombar-toshiba	1.3.6.1.4.1.14519.5.2.1.1.73893944592564393914850664065114264503
tc-cranio-ge	1.3.6.1.4.1.14519.5.2.1.168108118750662997610190426145248131156
tc-cranio-toshiba-1-1	1.3.6.1.4.1.14519.5.2.1.1.13283543701798953909250447816267469485
tc-cranio-toshiba-1-3	1.3.6.1.4.1.14519.5.2.1.1.41305744450559457338359468813037155369
tc-cranio-toshiba-2	1.3.6.1.4.1.14519.5.2.1.1.14497744963262297931514821102287067495
toracica-philips-1	1.3.6.1.4.1.14519.5.2.1.321467113895568429194153327571484687594
toracica-philips-2	1.3.6.1.4.1.14519.5.2.1.332624303456677711083649709587850123343
FIM_UIDS
df -h / | tail -1
mkdir -p "$RUNNER_TEMP/publicos"
LINHAS=32 python -I "$RUNNER_TEMP/baixa.py" "$RUNNER_TEMP/lista.tsv" "$RUNNER_TEMP/publicos"
ls "$RUNNER_TEMP/publicos" | wc -l; df -h / | tail -1
source "$RUNNER_TEMP/reais.sh"
frente; fechar; marca
t=$SECONDS; open -a "$APP" "$RUNNER_TEMP/publicos"/*/; sleep 8; clicar_isix "Copiar links"
B=$(find "$BANCO" -name "Database.sql" | head -1); echo "banco: $B"
for i in $(seq 1 60); do
  n=$(sqlite3 "file:$B?mode=ro" "select count(*) from ZSTUDY" 2>/dev/null); m=$(sqlite3 "file:$B?mode=ro" "select sum(ZNUMBEROFIMAGES) from ZSERIES" 2>/dev/null); [ "$m" = "$ant" ] && [ "${n:-0}" -ge 20 ] && break; ant=$m; sleep 5
done
echo "$n exames, $m imagens no banco em $((SECONDS - t)) s"; clicar_isix "Copiar links"; permitir
telas; novas 10; memoria
