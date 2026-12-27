"""Deterministic R2/Unreal verification independent of Unreal Engine."""

from __future__ import annotations

import json
import math
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
R2 = ROOT / "lab" / "R2"


def mat_mul(a, b):
    return [[sum(a[i][k] * b[k][j] for k in range(3)) for j in range(3)] for i in range(3)]


def mat_vec(a, v):
    return [sum(a[i][k] * v[k] for k in range(3)) for i in range(3)]


def transpose(a):
    return [[a[j][i] for j in range(3)] for i in range(3)]


def rodrigues(v):
    angle = math.sqrt(sum(x * x for x in v))
    if angle < 1.0e-8:
        return [[1.0, 0.0, 0.0], [0.0, 1.0, 0.0], [0.0, 0.0, 1.0]]
    x, y, z = (c / angle for c in v)
    c, s, one_c = math.cos(angle), math.sin(angle), 1.0 - math.cos(angle)
    return [
        [c + x * x * one_c, x * y * one_c - z * s, x * z * one_c + y * s],
        [y * x * one_c + z * s, c + y * y * one_c, y * z * one_c - x * s],
        [z * x * one_c - y * s, z * y * one_c + x * s, c + z * z * one_c],
    ]


def determinant(a):
    return (
        a[0][0] * (a[1][1] * a[2][2] - a[1][2] * a[2][1])
        - a[0][1] * (a[1][0] * a[2][2] - a[1][2] * a[2][0])
        + a[0][2] * (a[1][0] * a[2][1] - a[1][1] * a[2][0])
    )


def main():
    registration = json.loads((R2 / "registration.json").read_text(encoding="utf-8"))
    layout = json.loads((R2 / "layout.json").read_text(encoding="utf-8"))
    tracks = json.loads((R2 / "航拍相机.json").read_text(encoding="utf-8"))
    trees = json.loads((ROOT / "walk-src" / "r2-trees-data.json").read_text(encoding="utf-8"))

    origin_x, origin_z = registration["pixel_origin"]
    meters_per_pixel = registration["metres_per_rectified_pixel"]
    height_scale = layout["uniformScale"]
    centimeters_per_meter = 100.0

    # Pixel -> Unreal uses UE=(R2 X, R2 Z, R2 Y)*100. Inverse must recover
    # the exact input values, including fractional pixels and negative heights.
    samples = [(origin_x, origin_z, 0.0), (0.25, 1299.75, 4.125), (1500.5, 50.25, -0.7)]
    for px, pz, raw_height in samples:
        ue = (
            (px - origin_x) * meters_per_pixel * centimeters_per_meter,
            (pz - origin_z) * meters_per_pixel * centimeters_per_meter,
            raw_height * height_scale * centimeters_per_meter,
        )
        round_trip = (
            ue[0] / centimeters_per_meter / meters_per_pixel + origin_x,
            ue[1] / centimeters_per_meter / meters_per_pixel + origin_z,
            ue[2] / centimeters_per_meter / height_scale,
        )
        assert max(abs(a - b) for a, b in zip((px, pz, raw_height), round_trip)) < 1.0e-6

    all_shots = [shot for group in tracks for shot in group]
    assert len(all_shots) == 21
    assert sum(len(shot["pose"]) for shot in all_shots) == 5143
    assert len(trees) == 698

    flip = [[1.0, 0.0, 0.0], [0.0, -1.0, 0.0], [0.0, 0.0, -1.0]]
    gltf_to_ue = [[1.0, 0.0, 0.0], [0.0, 0.0, 1.0], [0.0, 1.0, 0.0]]
    ue_camera_local_to_godot = [[0.0, 1.0, 0.0], [0.0, 0.0, 1.0], [-1.0, 0.0, 0.0]]
    pose_count = 0
    first_pose_origin = None
    first_pose_fov = None
    for shot in all_shots:
        assert shot["end"] - shot["start"] == len(shot["pts"]) == len(shot["pose"])
        for pose in shot["pose"]:
            assert len(pose) >= 7
            rotation = rodrigues(pose[:3])
            inverse_rotation = transpose(rotation)
            godot_basis = mat_mul(inverse_rotation, flip)
            ue_basis = mat_mul(mat_mul(gltf_to_ue, godot_basis), ue_camera_local_to_godot)
            assert abs(determinant(ue_basis) - 1.0) < 1.0e-6
            origin = mat_vec(
                inverse_rotation,
                [-pose[3] * height_scale * 100.0, -pose[4] * height_scale * 100.0, -pose[5] * height_scale * 100.0],
            )
            ue_origin = mat_vec(gltf_to_ue, origin)
            assert all(math.isfinite(value) for value in (*ue_origin, *(value for row in ue_basis for value in row)))
            assert pose[6] > 0.0
            fov = math.degrees(2.0 * math.atan(225.0 / pose[6]))
            assert 0.0 < fov < 180.0
            if first_pose_origin is None:
                first_pose_origin = ue_origin
                first_pose_fov = fov
            pose_count += 1

    expected_first_origin = (-16119.618515168855, 26640.64818589269, 8849.609418948787)
    assert max(abs(actual - expected) for actual, expected in zip(first_pose_origin, expected_first_origin)) < 1.0e-6
    assert abs(first_pose_fov - 31.809822403744842) < 1.0e-12

    for x, z, height, radius in trees:
        ue_tree = (x * 100.0, z * 100.0, 0.0)
        assert all(math.isfinite(value) for value in (*ue_tree, radius))
        assert radius > 0.0 and height > 0.0

    print(f"R2 verification passed: {len(all_shots)} shots, {pose_count} poses, {len(trees)} trees")


if __name__ == "__main__":
    main()
