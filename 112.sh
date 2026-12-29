rato telas; echo "--- janelas (rato)"; rato janelas 2>&1 | head -20; echo "--- janelas (acessibilidade)"; janelas 2>&1 | head -20
sw_vers | tr '\n' ' '; system_profiler SPDisplaysDataType 2>/dev/null | head -20; top -l 1 -n 6 -o cpu -stats pid,command,cpu | tail -7; uptime
frente; sleep 2; foto depois
