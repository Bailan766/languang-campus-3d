"""Isolate CI builds from installed releases and from users' saved settings."""
import os
from pathlib import Path

if os.environ.get("CAMPUS_TEST_BUILD") != "1":
    raise SystemExit("Only for a disposable test checkout")
root = Path("godot-campus")
for filename, substitutions in {
    "project.godot": {"config/name=": '"蓝光中学 V8 测试版"'},
    "export_presets.cfg": {
        "package/unique_name=": '"com.languang.campus3d.preview"',
        "package/name=": '"蓝光中学测试版"',
        "version/name=": '"8-preview"',
        "application/product_name=": '"Languang Campus Preview"',
    },
}.items():
    path = root / filename
    lines = path.read_text(encoding="utf8").splitlines()
    for prefix, value in substitutions.items():
        index, = [i for i, line in enumerate(lines) if line.startswith(prefix)]
        lines[index] = prefix + value
    path.write_text("\n".join(lines) + "\n", encoding="utf8")
