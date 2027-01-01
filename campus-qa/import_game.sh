#!/usr/bin/env bash
set -euo pipefail
log=$1
first="${log%.log}-first.log"
timeout 360 xvfb-run -a ./godot --audio-driver Dummy --rendering-driver vulkan --rendering-method mobile --path godot-campus --import > "$first" 2>&1 || { tail -45 "$first"; exit 1; }
grep -F 'Vulkan' "$first"
# 4.4.1 on Mesa can report one shutdown error from the editor's rendering
# device. Require the exact source location and a clean second import.
python3 - "$first" <<'PY'
from pathlib import Path
import re
import sys
lines = Path(sys.argv[1]).read_text().splitlines()
seen = False
for i, line in enumerate(lines):
    if not re.search(r'(ERROR:|SCRIPT ERROR|SHADER ERROR|Parse Error|Compile Error|Failed to load)', line, re.I):
        continue
    if (seen or line.strip() != 'ERROR: This function (finalize) can only be called from the render thread.'
            or i + 1 >= len(lines) or lines[i+1].strip() != 'at: finalize (servers/rendering/rendering_device.cpp:7094)'
            or any(entry.startswith('res://') for entry in lines[i+1:])):
        sys.exit('\n'.join(lines[i:i+6]))
    seen = True
    print('::warning::Godot 4.4.1 editor shutdown after Vulkan import: ' + line)
PY
timeout 240 ./godot --headless --path godot-campus --import > "$log" 2>&1 || { tail -45 "$log"; exit 1; }
if grep -Ei 'SCRIPT ERROR|Parse Error|Compile Error|SHADER ERROR|ERROR:|Failed to load' "$log"; then exit 1; fi
for scene in campus_hq campus_tree_hq campus_vehicles hero_jk_girl hero_languang_girl hero_boy_uniform hero_vice_tommy; do
    test -s "godot-campus/assets/$scene.glb.import"
    test -s godot-campus/.godot/imported/"$scene.glb-"*.scn
done
