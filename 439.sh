telas() { osascript "$RUNNER_TEMP/telas.scpt.txt" | grep -v '^    \[missing\|^ *$'; }
B=~/"Exames/IsiX Data/Database.sql"; q() { sqlite3 -readonly "$B" "$1"; }
clicar_isix "Copiar arquivos"; for i in $(seq 1 40); do [ "$(q 'select count(*) from ZSTUDY' 2>/dev/null)" = 4 ] && break; sleep 2; done; sleep 8
q 'select ZACCESSIONNUMBER, ZNAME, ZMODALITY, ZNUMBEROFIMAGES from ZSTUDY'
abrir PL03261229 6; sleep 6; rato clique "$(na_imagem t2_tse_tra 64 64)"; sleep 1; teclar l; sleep 1
p() { local q; q="$(na_imagem t2_tse_tra $1 $2)"; echo "${q#@}"; }
rato linha "@$(p 32 64),$(p 96 64)" "@$(p 64 40),$(p 64 88)"; sleep 1; printf "" | pbcopy; sete 5 "control down, option down"; sleep 3; echo "copiado: $(pbpaste)"; foto medido
