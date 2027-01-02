echo "foco: $(foco)"; date +%H:%M:%S; echo "imagens: $(imagens)"; rato janelas | head -30; echo "-- lugares"; lugares
echo "-- registro"; log show --start "2027-01-02 02:48:40" --end "2027-01-02 02:52:10" --style compact --predicate 'subsystem == "app.neurolaudo.isixplugin"' 2>/dev/null | grep -v "^Timestamp" | sed 's/^[0-9-]* \([0-9:.]*\).*isixplugin[^ ]* */\1  /' | tail -40
fotos agora
