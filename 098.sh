source "$RUNNER_TEMP/passos/compilar.sh"; frente
sed -i '' 's/wheel1: 1,/wheel1: Int32(a[4])!,/' "$RUNNER_TEMP/opt.swift"; xcrun swiftc -o "$RUNNER_TEMP/opt" "$RUNNER_TEMP/opt.swift" 2>&1 | grep error
rato clique @345,300; sleep 0.4
"$RUNNER_TEMP/opt" 345 300 3 -1; sleep 1; foto h1
"$RUNNER_TEMP/opt" 345 300 4 -1; sleep 1; foto h2
"$RUNNER_TEMP/opt" 345 300 9 1; sleep 1; foto h3
