agora; menu "Janela|Window" "banco DB" 2>&1 | head -3; sleep 1; "$RUNNER_TEMP/todas" | grep banco
log show --last 100s --style compact --predicate 'process == "IsiX DICOM Viewer"' 2>/dev/null | grep -vE "xpc:|CoreData|TCC|CFNetwork|launchservicesd|AutomaticTermination" | cut -c1-210 | head -70
