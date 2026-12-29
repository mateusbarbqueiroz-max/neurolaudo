csrutil status; U=$(id -u); S=com.apple.iconservices.iconservicesagent
launchctl bootout gui/$U/$S; echo "bootout: $?"; launchctl disable gui/$U/$S; echo "disable: $?"; pkill -9 iconservicesagent; launchctl print gui/$U/$S 2>&1 | grep -E "state|runs|Could not" | head -3
sleep 6; janelas; rato janelas | head -5; tail -3 "$RUNNER_TEMP/isix-saida.txt" | cut -c1-160; foto agora
