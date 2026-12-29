# Conferência do PACS: um "OsiriX" de mentira com dois servidores, o de teste e um endereço que não responde.
ID=com.exemplo.osirixteste
defaults write $ID SERVERS -array '{Description="PACS de teste"; AETitle=PACSFALSO; Address="127.0.0.1"; Port=11112; Activated=1; QR=1; Send=1; retrieveMode=0; TransferSyntax=0;}' '{Description=Hospital; AETitle=OUTRO; Address="10.255.255.1"; Port=104; Activated=1; QR=1; Send=1;}'
defaults write $ID AETITLE ISIXTESTE; defaults write $ID AEPORT 11113
curl -fsSL https://raw.githubusercontent.com/mateusbarbqueiroz-max/neurolaudo/mesa-codigo/mac/conferir-pacs.sh -o "$RUNNER_TEMP/conferir-pacs.sh"
bash "$RUNNER_TEMP/conferir-pacs.sh"; echo "=== área de transferência"; pbpaste | wc -l
echo "=== copiar com o IsiX aberto"; bash "$RUNNER_TEMP/conferir-pacs.sh" copiar
