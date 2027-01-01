"""Download genuine CC0 1K PBR textures, 3x 2K Sky Panoramas & synthesize weathering detail map (v6.0.0).

Usage:
  python3 fetch_cc0_pbr.py <tex_work_dir>

Outputs into <tex_work_dir>:
  - tex/{brick,paving,asphalt,grass,plaster,wood}_{color,normal,roughness}.png
  - sky_hdri_2k.hdr     (Cycles 2K HDRI)
  - sky_day_2k.jpg      (2048x1024 AgX-tonemapped real cloudy sky panorama for Godot PanoramaSkyMaterial)
  - sky_sunset_2k.jpg   (2048x1024 golden sunset panorama)
  - sky_night_2k.jpg    (2048x1024 clear deep-night starry panorama)
  - detail_noise.png    (512x512 seamless macro weathering grayscale detail map)
"""
import io
import json
import math
import sys
import urllib.request
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

HEADERS = {"User-Agent": "LanguangCampus3D-Builder/6.0"}

PBR_ASSETS = {
    "brick":   "red_brick_03",
    "paving":  "concrete_pavers_02",
    "asphalt": "asphalt_02",
    "grass":   "aerial_grass_rock",
    "plaster": "plastered_wall",
    "wood":    "wood_planks",
}

SKY_ASSETS = {
    "day":    ("kloofendal_48d_partly_cloudy_puresky", 1.15),
    "sunset": ("qwantani_dusk_2_puresky", 1.25),
    "night":  ("rogland_clear_night", 1.85),
}


def _fetch_bytes(url: str, timeout: int = 30) -> bytes:
    req = urllib.request.Request(url, headers=HEADERS)
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        return resp.read()


def _pick_map_url(data: dict, key: str, res_order=("1k", "2k")) -> str | None:
    block = data.get(key)
    if not isinstance(block, dict):
        return None
    for res in res_order:
        rdict = block.get(res)
        if not isinstance(rdict, dict):
            continue
        for fmt in ("jpg", "png"):
            fdict = rdict.get(fmt)
            if isinstance(fdict, dict) and "url" in fdict:
                return fdict["url"]
    return None


def _decode_rgbe_hdr(raw: bytes) -> np.ndarray | None:
    """Decode standard Radiance .hdr (RGBE, RLE or uncompressed) to float32 linear RGB array."""
    pos = 0
    n = len(raw)
    while pos < n:
        nl = raw.find(b"\n", pos)
        if nl < 0:
            return None
        line = raw[pos:nl].decode("ascii", errors="ignore").strip()
        pos = nl + 1
        if line == "":
            break
    nl = raw.find(b"\n", pos)
    if nl < 0:
        return None
    dim_line = raw[pos:nl].decode("ascii", errors="ignore").strip().split()
    pos = nl + 1
    if len(dim_line) != 4:
        return None
    h = int(dim_line[1])
    w = int(dim_line[3])
    buf = memoryview(raw)
    rgbe = np.empty((h, w, 4), dtype=np.uint8)
    for y in range(h):
        if pos + 4 > n:
            return None
        b0, b1, b2, b3 = buf[pos], buf[pos + 1], buf[pos + 2], buf[pos + 3]
        if b0 == 2 and b1 == 2 and ((b2 << 8) | b3) == w:
            pos += 4
            for ch in range(4):
                x = 0
                while x < w:
                    val = buf[pos]
                    pos += 1
                    if val > 128:
                        cnt = val - 128
                        rep = buf[pos]
                        pos += 1
                        rgbe[y, x : x + cnt, ch] = rep
                        x += cnt
                    else:
                        cnt = val
                        rgbe[y, x : x + cnt, ch] = np.frombuffer(buf[pos : pos + cnt], dtype=np.uint8)
                        pos += cnt
                        x += cnt
        else:
            row_bytes = w * 4
            rgbe[y] = np.frombuffer(buf[pos : pos + row_bytes], dtype=np.uint8).reshape(w, 4)
            pos += row_bytes

    rgb = rgbe[..., :3].astype(np.float32) + 0.5
    exp = rgbe[..., 3:4].astype(np.int32) - 136
    scale = np.where(rgbe[..., 3:4] > 0, np.ldexp(np.ones_like(exp, dtype=np.float32), exp), 0.0)
    return rgb * scale


def _smooth_mask(mask: np.ndarray, sigma: float = 1.2) -> np.ndarray:
    """Separable 2D Gaussian filter (periodic along panorama U, clamped along V) to prevent blockiness."""
    rad = max(1, int(math.ceil(sigma * 2.5)))
    offsets = np.arange(-rad, rad + 1, dtype=np.float32)
    kernel = np.exp(-0.5 * (offsets / sigma) ** 2)
    kernel /= kernel.sum()
    horiz = np.zeros_like(mask, dtype=np.float32)
    for idx, w in zip(offsets.astype(int), kernel):
        horiz += np.roll(mask, idx, axis=1) * w
    padded = np.pad(horiz, ((rad, rad), (0, 0)), mode="edge")
    vert = np.zeros_like(mask, dtype=np.float32)
    for i, w in enumerate(kernel):
        vert += padded[i : i + mask.shape[0]] * w
    return vert


def _tonemap_hdr_to_srgb(hdr_rgb: np.ndarray, exposure: float = 1.15) -> np.ndarray:
    """Smooth Filmic/ACES-like tonemap preserving natural cloud highlight rolloff -> 2048x1024 float32 RGB [0..255]."""
    x = np.maximum(0.0, hdr_rgb * exposure)
    # Filmic curve keeping sky blue rich while gently rolling off sun/cloud highlights
    mapped = (x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14)
    mapped = np.clip(mapped, 0.0, 1.0)
    srgb = np.where(mapped <= 0.0031308, mapped * 12.92, 1.055 * np.power(mapped, 1.0 / 2.4) - 0.055)
    arr = np.clip(srgb, 0.0, 1.0) * 255.0
    if arr.shape[:2] != (1024, 2048):
        chans = [
            np.asarray(
                Image.fromarray(arr[..., c].astype(np.float32), mode="F").resize((2048, 1024), Image.Resampling.LANCZOS),
                dtype=np.float32,
            )
            for c in range(3)
        ]
        arr = np.stack(chans, axis=-1)
    return np.clip(arr, 0.0, 255.0).astype(np.float32)


def _tileable_fbm(h: int, w: int, octaves=(6, 12, 24, 48), weights=(0.48, 0.28, 0.16, 0.08), seed: int = 17) -> np.ndarray:
    """Periodic Fourier/bilinear octave noise that wraps seamlessly in U (360-deg panorama) and V."""
    rng = np.random.default_rng(seed)
    acc = np.zeros((h, w), dtype=np.float32)
    for freq, wt in zip(octaves, weights):
        gh, gw = max(2, freq), max(4, freq * 2)
        grid = rng.uniform(0.0, 1.0, (gh, gw)).astype(np.float32)
        gimg = Image.fromarray((grid * 255.0).astype(np.uint8), "L").resize((w, h), Image.Resampling.BICUBIC)
        acc += (np.asarray(gimg, dtype=np.float32) / 255.0) * wt
    return acc / max(1e-5, sum(weights))


def _gen_fallback_sky(variant: str) -> np.ndarray:
    """Photorealistic procedural 2048x1024 equirectangular fallback sky if Poly Haven is unreachable."""
    w, h = 2048, 1024
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u = xx / w
    v = 1.0 - (yy / h)  # 1.0 zenith, 0.5 horizon, 0.0 nadir
    alt = np.clip((v - 0.5) * 2.0, -1.0, 1.0)
    sky_up = np.clip(alt, 0.0, 1.0)
    noise = _tileable_fbm(h, w, octaves=(5, 11, 22, 44), seed=41 if variant == "day" else 83)

    if variant == "day":
        top = np.array([48.0, 108.0, 198.0], dtype=np.float32)
        hor = np.array([186.0, 214.0, 238.0], dtype=np.float32)
        gnd = np.array([86.0, 94.0, 88.0], dtype=np.float32)
        base = hor * ((1.0 - sky_up) ** 1.45)[..., None] + top * (1.0 - (1.0 - sky_up) ** 1.45)[..., None]
        clouds = np.clip((noise - 0.48) * 3.8, 0.0, 1.0) * np.clip((alt - 0.03) * 4.5, 0.0, 1.0)
        cld_col = np.array([250.0, 250.0, 252.0], dtype=np.float32)
        col = base * (1.0 - clouds[..., None] * 0.82) + cld_col * (clouds[..., None] * 0.82)
        col = np.where((alt >= 0.0)[..., None], col, gnd * (1.0 + alt[..., None] * 0.4))
    elif variant == "sunset":
        top = np.array([24.0, 42.0, 94.0], dtype=np.float32)
        mid = np.array([152.0, 92.0, 118.0], dtype=np.float32)
        hor = np.array([248.0, 154.0, 88.0], dtype=np.float32)
        gnd = np.array([44.0, 36.0, 48.0], dtype=np.float32)
        t1 = np.clip(sky_up * 2.6, 0.0, 1.0)[..., None]
        t2 = np.clip((sky_up - 0.35) * 1.54, 0.0, 1.0)[..., None]
        base = hor * (1.0 - t1) + mid * t1
        base = base * (1.0 - t2) + top * t2
        sun_glow = np.exp(-(((u - 0.32) * 4.5) ** 2 + (alt * 5.2) ** 2))
        base += np.array([255.0, 195.0, 120.0], dtype=np.float32) * sun_glow[..., None] * 0.55
        clouds = np.clip((noise - 0.46) * 3.2, 0.0, 1.0) * np.clip((alt - 0.02) * 4.0, 0.0, 1.0)
        cld_col = np.array([245.0, 148.0, 110.0], dtype=np.float32)
        col = base * (1.0 - clouds[..., None] * 0.65) + cld_col * (clouds[..., None] * 0.65)
        col = np.where((alt >= 0.0)[..., None], col, gnd)
    else:
        top = np.array([6.0, 12.0, 30.0], dtype=np.float32)
        hor = np.array([24.0, 34.0, 62.0], dtype=np.float32)
        gnd = np.array([12.0, 14.0, 22.0], dtype=np.float32)
        base = hor * ((1.0 - sky_up) ** 1.3)[..., None] + top * (1.0 - (1.0 - sky_up) ** 1.3)[..., None]
        col = np.where((alt >= 0.0)[..., None], base, gnd)
        rng = np.random.default_rng(777)
        sy = rng.integers(32, h // 2 - 20, size=900)
        sx = rng.integers(0, w, size=900)
        br = rng.uniform(135.0, 255.0, size=900)
        for y_i, x_i, b_v in zip(sy, sx, br):
            col[y_i, x_i] = np.clip(col[y_i, x_i] + b_v, 0.0, 255.0)

    return np.clip(col, 0.0, 255.0).astype(np.float32)


def _grade_day_sky(day: np.ndarray) -> np.ndarray:
    """Infuse Makoto Shinkai cobalt-cerulean zenith & crisp luminous clouds in-memory (no 4:2:0 JPEG roundtrip)."""
    h = day.shape[0]
    y = np.arange(h, dtype=np.float32)[:, None]
    altitude = np.clip(1.0 - 2.0 * y / h, 0.0, 1.0)
    # Identify clear blue sky pixels vs bright white clouds; smooth mask to avoid macroblock/chroma edges
    raw_blue_excess = np.clip((day[..., 2] - np.maximum(day[..., 0], day[..., 1])) / 90.0, 0.0, 1.0)
    blue_excess = _smooth_mask(raw_blue_excess, sigma=1.4)
    luma = (day[..., 0] * 0.299 + day[..., 1] * 0.587 + day[..., 2] * 0.114)[..., None]
    vivid = luma + (day - luma) * 1.24
    cobalt_zenith = np.array([18.0, 96.0, 232.0], dtype=np.float32)
    cyan_horizon = np.array([168.0, 222.0, 252.0], dtype=np.float32)
    sky_grad = cyan_horizon + (cobalt_zenith - cyan_horizon) * (altitude ** 0.72)[..., None]
    # Push clear sky toward vibrant cobalt while keeping sunlit clouds crisp luminous white
    sky_blend = (blue_excess * np.clip(altitude * 4.5, 0.0, 1.0))[..., None] * 0.52
    graded = vivid * (1.0 - sky_blend) + sky_grad * sky_blend
    cloud_hi = _smooth_mask(np.clip((luma[..., 0] - 170.0) / 85.0, 0.0, 1.0) * (1.0 - blue_excess), sigma=1.1)[..., None]
    graded = graded * (1.0 - cloud_hi * 0.25) + np.array([255.0, 253.0, 248.0], dtype=np.float32) * (cloud_hi * 0.25)
    above = np.clip((h * 0.5 + 18.0 - y) / 24.0, 0.0, 1.0)[..., None]
    return np.clip(day * (1.0 - above) + graded * above, 0.0, 255.0).astype(np.float32)


def _dusk_clouds(day: np.ndarray, dusk: np.ndarray) -> np.ndarray:
    """Combine the two in-memory CC0 domes into a Makoto Shinkai / film-grade pink-violet-gold dusk dome."""
    h = day.shape[0]
    y = np.arange(h, dtype=np.float32)
    altitude = np.clip(1.0 - 2.0 * y / h, 0.0, 1.0)
    source = day[(h * 0.5 * (1.0 - altitude ** 0.78)).astype(int)]
    raw_cloud = np.clip((source[..., 0] / np.maximum(source[..., 2], 1.0) - 0.46) * 2.15, 0.0, 1.0)
    cloud = _smooth_mask(raw_cloud, sigma=1.3)
    altitude = altitude[:, None]
    cloud *= np.clip(altitude * 12.0, 0.0, 1.0)
    sun = _smooth_mask(np.clip((dusk[..., 0] - 182.0) / 73.0, 0.0, 1.0), sigma=1.0)
    warm = np.clip(0.54 * sun + np.exp(-((altitude - 0.12) / 0.20) ** 2) * 0.72, 0.0, 1.0)

    def blend(a, b, amount):
        return a + (b - a) * amount[..., None]

    # Deep cobalt-indigo zenith -> twilight violet-blue mid -> golden-coral horizon (Ref #3 & #5)
    sky = blend(np.array([138.0, 108.0, 168.0], dtype=np.float32), np.array([18.0, 40.0, 122.0], dtype=np.float32), np.clip(altitude * 1.48, 0.0, 1.0))
    sky = blend(sky, np.array([254.0, 148.0, 88.0], dtype=np.float32), warm * np.exp(-altitude * 3.3))
    color = blend(np.array([76.0, 82.0, 152.0], dtype=np.float32), np.array([255.0, 164.0, 116.0], dtype=np.float32), warm)
    color *= 0.70 + 0.44 * source[..., 0:1] / 255.0
    rim = _smooth_mask(np.clip(cloud - np.roll(cloud, -4, axis=0), 0.0, 1.0), sigma=0.9)
    color += rim[..., None] * np.array([98.0, 64.0, 28.0], dtype=np.float32)
    sky = blend(sky, color, cloud * 0.94)
    sky += (sun ** 4 * np.exp(-altitude * 3.1))[..., None] * np.array([118.0, 92.0, 52.0], dtype=np.float32)
    ground = dusk * np.array([0.34, 0.32, 0.46], dtype=np.float32)
    result = blend(ground, sky, np.clip((h * 0.5 + 42.0 - y[:, None]) / 42.0, 0.0, 1.0))
    return np.clip(result, 0.0, 255.0).astype(np.float32)


def _generate_detail_noise(out_path: Path) -> None:
    """Synthesize a seamless 512x512 organic weathering map in 0.80-1.00 range (mean ~0.90) for clean BLEND_MODE_MUL."""
    w = h = 512
    n_coarse = _tileable_fbm(h, w, octaves=(4, 8, 16, 32), weights=(0.45, 0.28, 0.17, 0.10), seed=2026)
    rng = np.random.default_rng(909)
    micro = rng.normal(0.0, 0.025, (h, w)).astype(np.float32)
    val = 0.90 + (n_coarse - 0.50) * 0.22 + micro
    gray = np.clip(val * 255.0, 0.0, 255.0).astype(np.uint8)
    img = Image.fromarray(gray, "L").convert("RGB").filter(ImageFilter.GaussianBlur(radius=0.6))
    img.save(out_path, "PNG", optimize=True)
    print(f"[PBR Weathering] Synthesized {out_path.name} ({out_path.stat().st_size / 1024:.1f} KB)")


def main() -> None:
    tex_work = Path(sys.argv[1] if len(sys.argv) > 1 else "tex_work").resolve()
    tex_dir = tex_work / "tex"
    tex_dir.mkdir(parents=True, exist_ok=True)

    ok_sets = 0
    for pack, asset_id in PBR_ASSETS.items():
        try:
            meta = json.loads(_fetch_bytes(f"https://api.polyhaven.com/files/{asset_id}", timeout=15))
            maps = {
                "color":     _pick_map_url(meta, "Diffuse"),
                "normal":    _pick_map_url(meta, "nor_gl"),
                "roughness": _pick_map_url(meta, "Rough"),
            }
            saved_here = 0
            for suffix, url in maps.items():
                if not url:
                    continue
                raw = _fetch_bytes(url, timeout=30)
                img = Image.open(io.BytesIO(raw)).convert("RGB")
                if img.size != (1024, 1024):
                    img = img.resize((1024, 1024), Image.Resampling.LANCZOS)
                out_p = tex_dir / f"{pack}_{suffix}.png"
                img.save(out_p, "PNG", optimize=True)
                saved_here += 1
            print(f"[PolyHaven CC0] {asset_id} -> {pack} ({saved_here}/3 1024px maps)")
            ok_sets += 1
        except Exception as exc:
            print(f"[PolyHaven CC0] Fallback for {asset_id}: {exc}")

    # 3x 2K Real Sky Panoramas (day, sunset, night) + Cycles HDRI
    # Keep all sky buffers in float32 memory until final save (4:4:4 subsampling=0, quality=97)
    sky_arrays: dict[str, np.ndarray] = {}
    for variant, (asset_id, exposure) in SKY_ASSETS.items():
        try:
            meta = json.loads(_fetch_bytes(f"https://api.polyhaven.com/files/{asset_id}", timeout=15))
            hdr_url = meta.get("hdri", {}).get("2k", {}).get("hdr", {}).get("url")
            if hdr_url:
                hdr_bytes = _fetch_bytes(hdr_url, timeout=45)
                if variant == "day":
                    (tex_work / "sky_hdri_2k.hdr").write_bytes(hdr_bytes)
                    print(f"[PolyHaven CC0] Saved Cycles 2K HDRI {asset_id} ({len(hdr_bytes) / 1024 / 1024:.2f} MB)")
                decoded = _decode_rgbe_hdr(hdr_bytes)
                if decoded is not None:
                    sky_arrays[variant] = _tonemap_hdr_to_srgb(decoded, exposure=exposure)
                    print(f"[PolyHaven CC0] Tonemapped {asset_id} -> in-memory 2K buffer ({variant})")
        except Exception as exc:
            print(f"[PolyHaven CC0] Sky {variant} ({asset_id}) network/decode fallback: {exc}")

        if variant not in sky_arrays:
            sky_arrays[variant] = _gen_fallback_sky(variant)
            print(f"[Fallback Sky] Generated procedural 2K panorama buffer ({variant})")

    # Retain the photographed cloud contrast. Reserve the stronger grade for dusk.
    sky_arrays["day"] = .84*sky_arrays["day"] + .16*_grade_day_sky(sky_arrays["day"])
    sky_arrays["sunset"] = _dusk_clouds(sky_arrays["day"], sky_arrays["sunset"])

    for variant, arr in sky_arrays.items():
        jpg_path = tex_work / f"sky_{variant}_2k.jpg"
        Image.fromarray(np.clip(arr, 0.0, 255.0).astype(np.uint8), "RGB").save(
            jpg_path, "JPEG", quality=97, subsampling=0, optimize=True
        )
        print(f"[Sky Export] Saved {jpg_path.name} ({jpg_path.stat().st_size / 1024:.1f} KB, q=97, 4:4:4)")

    _generate_detail_noise(tex_work / "detail_noise.png")
    print(f"Finished Poly Haven CC0 fetch ({ok_sets}/{len(PBR_ASSETS)} PBR sets, 3x 2K skies, detail_noise.png).")


if __name__ == "__main__":
    main()
