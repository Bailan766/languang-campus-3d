#!/usr/bin/env bash
set -euo pipefail
export XDG_DATA_HOME="$RUNNER_TEMP/data-import"
timeout 360 xvfb-run -a ./godot --audio-driver Dummy --rendering-driver vulkan --rendering-method mobile --path godot-campus --import > logs/import.log 2>&1 || { tail -60 logs/import.log; exit 1; }
if grep -Ei 'SCRIPT ERROR|Parse Error|Compile Error|SHADER ERROR|^ERROR:' logs/import.log; then exit 1; fi
touch logs/import-ok
fail=0
for name in navigation journal feel exploration; do
    export XDG_DATA_HOME="$RUNNER_TEMP/data-$name"
    log="logs/$name.log"
    if ! timeout 220 ./godot --headless --path godot-campus --script "res://verify_$name.gd" > "$log" 2>&1; then
        fail=1
    fi
    cat "$log"
    if ! grep -q 'failures=0' "$log" || grep -Ei 'SCRIPT ERROR|Parse Error|Compile Error|SHADER ERROR|^ERROR:' "$log"; then
        fail=1
    fi
done
exit "$fail"
