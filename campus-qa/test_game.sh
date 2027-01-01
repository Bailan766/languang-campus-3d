#!/usr/bin/env bash
set -euo pipefail
export XDG_DATA_HOME="$RUNNER_TEMP/data-import"
bash campus-qa/import_game.sh logs/import.log
touch logs/import-ok
fail=0
for name in navigation journal feel exploration; do
    export XDG_DATA_HOME="$RUNNER_TEMP/data-$name"
    log="logs/$name.log"
    if ! timeout 260 ./godot --verbose --display-driver x11 --audio-driver Dummy --rendering-method gl_compatibility --windowed --resolution 1280x720 --path godot-campus --script "res://verify_$name.gd" > "$log" 2>&1; then
        fail=1
    fi
    grep -E 'failures=|FAIL |ERROR:|Leaked instance|Resource still in use' "$log" || tail -35 "$log"
    if ! grep -q 'failures=0' "$log" || grep -Ei 'SCRIPT ERROR|Parse Error|Compile Error|SHADER ERROR|ERROR:' "$log"; then
        fail=1
    fi
done
exit "$fail"
