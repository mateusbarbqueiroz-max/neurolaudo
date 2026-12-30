ls "$RUNNER_TEMP/grande"; tail -2 "$RUNNER_TEMP/grande.txt"; df -h / | tail -1
fechar; open -a "$APP" "$RUNNER_TEMP/grande"; sleep 4; clicar_isix "Copiar links"; sleep 45; permitir; fechar
