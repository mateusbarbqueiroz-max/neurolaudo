log show --start "2027-01-02 03:36:05" --end "2027-01-02 03:36:50" --style compact --predicate 'subsystem == "app.neurolaudo.isixplugin"' 2>/dev/null | grep -v "^Timestamp" | sed 's/^[0-9-]* \([0-9:.]*\).*isixplugin[^ ]* */\1  /'
echo "== ativações"
log show --start "2027-01-02 03:36:05" --end "2027-01-02 03:36:50" --style compact --predicate 'process == "loginwindow" OR process == "WindowServer" OR process == "launchservicesd"' 2>/dev/null | grep -i "front\|activat\|fullscreen\|space" | cut -c12-260 | tail -40
