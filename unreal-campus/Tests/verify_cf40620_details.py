#!/usr/bin/env python3
"""Deterministic verification of cf40620 photo/video integration across JSON manifest, Blender scripts, and WebGL details."""

import importlib.util
import json
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def main() -> None:
    manifest_path = ROOT / "unreal-campus" / "Content" / "Data" / "campus_real_props.json"
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    assert manifest["total_assets"] == 41, manifest["total_assets"]
    assert len(manifest["assets"]) == 41, len(manifest["assets"])

    with tempfile.TemporaryDirectory() as tmp:
        out_dir = Path(tmp)
        old_argv = sys.argv[:]
        sys.argv = ["gen_signs.py", str(out_dir / "payload"), str(out_dir / "work")]
        try:
            spec = importlib.util.spec_from_file_location("gen_signs", ROOT / "blender_build" / "gen_signs.py")
            gen_signs = importlib.util.module_from_spec(spec)
            assert spec and spec.loader
            spec.loader.exec_module(gen_signs)
        finally:
            sys.argv = old_argv

        banner_png = out_dir / "classroom_rear_banner.png"
        task_png = out_dir / "classroom_daily_task_board.png"
        charts_png = out_dir / "classroom_wall_charts.png"
        gen_signs.save_classroom_rear_banner(banner_png)
        gen_signs.save_classroom_daily_task_board(task_png)
        gen_signs.save_classroom_wall_charts(charts_png)
        for p in (banner_png, task_png, charts_png):
            assert p.is_file() and p.stat().st_size > 4096, f"Missing or tiny PNG: {p}"

    # Verify build_campus_hq.py & r2-details.js retain all required cf40620 features
    hq_text = (ROOT / "blender_build" / "build_campus_hq.py").read_text(encoding="utf-8")
    for token in (
        "Classroom_DailyTaskBoard",
        "Classroom_RearBanner",
        "180.0",
        "1050.0",
        "Campus_Cf40620_RealDetails",
    ):
        assert token in hq_text, f"Missing token in build_campus_hq.py: {token}"

    details_text = (ROOT / "walk-src" / "r2-details.js").read_text(encoding="utf-8")
    for token in (
        "trussInst",
        "exitInst",
        "kioskBodyInst",
        "picnicTopInst",
        "cfAcInst",
        "crFanGroup",
        "jugInst",
        "ginkgoInst",
        "aptInst",
        "落实“背会、听懂、会做”",
        "每日学习任务",
    ):
        assert token in details_text, f"Missing token in r2-details.js: {token}"

    print("cf40620 detail verification passed: 41 media indexed, 3 Classroom 101 PNGs rendered, Blender & Three.js props verified")


if __name__ == "__main__":
    main()
