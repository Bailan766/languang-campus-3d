"""Generate 2048x2048 & 1024x1024 stylized-realistic character & GTA plate textures for v5.0.0.

Usage:
  python gen_character_textures.py <out_dir>

Outputs:
  - face_girl.png               (2048x2048 porcelain anime-realistic skin, multi-ring jewel eyes, lashes, lips)
  - face_boy.png                (1024x1024 clean expressive teen boy face)
  - hair_strand.png             (1024x1024 dark silk anisotropic hair strand texture)
  - uniform_languang_winter.png (1024x1024 Languang winter track jacket navy/white V-chevron/yellow + school crest)
  - uniform_jk_sailor.png       (1024x1024 Navy JK sailor uniform with cream collar & double crimson stripes)
  - uniform_boy_languang.png    (1024x1024 Boy Languang winter track jacket variant)
  - plush_cat.png               (512x512 Hachiware blue-white cat plushie charm face)
  - license_plate.png           (512x160 Chinese blue-white plate 陕E·LG2008)
"""
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont


OUT_DIR = Path(sys.argv[1] if len(sys.argv) > 1 else "tex_work").resolve()
OUT_DIR.mkdir(parents=True, exist_ok=True)


def _clamp01(x):
    return np.clip(x, 0.0, 1.0)


def _find_font(size: int):
    for p in (
        "/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc",
        "/usr/share/fonts/noto-cjk/NotoSansCJK-Bold.ttc",
        "/usr/share/fonts/truetype/noto/NotoSansCJK-Bold.ttc",
        "C:/Windows/Fonts/msyhbd.ttc",
    ):
        if Path(p).is_file():
            try:
                return ImageFont.truetype(p, size)
            except Exception:
                pass
    return ImageFont.load_default()


def make_face_texture(path: Path, is_boy: bool = False) -> None:
    """2048x2048 (girl) or 1024x1024 (boy) front-projected porcelain skin + detailed jewel eyes."""
    w = h = 1024 if is_boy else 2048
    scale = w / 1024.0
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u = xx / w
    v = 1.0 - (yy / h)

    # Warm fair natural skin tone
    skin_r = np.full((h, w), 240.0 if is_boy else 249.0, dtype=np.float32)
    skin_g = np.full((h, w), 213.0 if is_boy else 225.0, dtype=np.float32)
    skin_b = np.full((h, w), 194.0 if is_boy else 208.0, dtype=np.float32)

    rad_c = np.sqrt(((u - 0.5) / 0.42) ** 2 + ((v - 0.48) / 0.44) ** 2)
    rim_warm = _clamp01((rad_c - 0.55) / 0.45)
    skin_r -= rim_warm * 14.0
    skin_g -= rim_warm * 22.0
    skin_b -= rim_warm * 24.0

    # Soft peach-rose cheek blush
    blush_str = 0.10 if is_boy else 0.26
    for cx in (0.31, 0.69):
        dist_blush = np.sqrt(((u - cx) / 0.115) ** 2 + ((v - 0.425) / 0.068) ** 2)
        blush = np.exp(-(dist_blush ** 2) * 2.1) * blush_str
        skin_r = skin_r * (1.0 - blush) + 245.0 * blush
        skin_g = skin_g * (1.0 - blush) + 146.0 * blush
        skin_b = skin_b * (1.0 - blush) + 142.0 * blush

    # Subtle nose bridge highlight & tip shadow
    nose_hl = np.exp(-(((u - 0.50) / 0.014) ** 2 + ((v - 0.485) / 0.065) ** 2) * 2.2) * 0.24
    skin_r += nose_hl * (255.0 - skin_r)
    skin_g += nose_hl * (252.0 - skin_g)
    skin_b += nose_hl * (246.0 - skin_b)
    nose_tip_sh = np.exp(-(((u - 0.50) / 0.020) ** 2 + ((v - 0.415) / 0.013) ** 2) * 2.6) * 0.22
    skin_r *= 1.0 - nose_tip_sh * 0.10
    skin_g *= 1.0 - nose_tip_sh * 0.16
    skin_b *= 1.0 - nose_tip_sh * 0.18

    # Soft smiling lips
    lip_u = (u - 0.50) / (0.054 if not is_boy else 0.048)
    lip_v = (v - 0.305) / (0.022 if not is_boy else 0.017)
    lip_dist = np.sqrt(lip_u ** 2 + lip_v ** 2)
    lip_mask = _clamp01((1.0 - lip_dist) * 3.8)
    mouth_line = np.exp(-(((v - 0.307) / 0.0036) ** 2)) * _clamp01((1.0 - np.abs(u - 0.50) / 0.050) * 2.2)
    lip_blend = 0.24 if is_boy else 0.38
    skin_r = skin_r * (1.0 - lip_mask * lip_blend) + 232.0 * (lip_mask * lip_blend)
    skin_g = skin_g * (1.0 - lip_mask * lip_blend) + 124.0 * (lip_mask * lip_blend)
    skin_b = skin_b * (1.0 - lip_mask * lip_blend) + 124.0 * (lip_mask * lip_blend)
    if not is_boy:
        lip_gl = np.exp(-(((u - 0.50) / 0.020) ** 2 + ((v - 0.295) / 0.005) ** 2) * 2.5) * 0.44
        skin_r += lip_gl * (255.0 - skin_r)
        skin_g += lip_gl * (242.0 - skin_g)
        skin_b += lip_gl * (242.0 - skin_b)
    skin_r *= 1.0 - mouth_line * 0.46
    skin_g *= 1.0 - mouth_line * 0.58
    skin_b *= 1.0 - mouth_line * 0.56

    rgb = np.stack([skin_r, skin_g, skin_b], axis=-1).clip(0, 255).astype(np.uint8)
    img = Image.fromarray(rgb, "RGB")
    draw = ImageDraw.Draw(img, "RGBA")

    def px(uu, vv):
        return (uu * w, (1.0 - vv) * h)

    for side in (-1, 1):
        eu = 0.50 + side * 0.145
        ev = 0.508
        rx = 0.066 if is_boy else 0.078
        ry = 0.038 if is_boy else 0.048

        # Sclera almond
        pts_sclera = []
        for k in range(44):
            ang = 2.0 * math.pi * k / 44.0
            du = rx * math.cos(ang)
            dv = ry * math.sin(ang) * (1.08 if math.sin(ang) > 0 else 0.86)
            pts_sclera.append(px(eu + du, ev + dv))
        draw.polygon(pts_sclera, fill=(252, 251, 253, 255))

        # Soft upper eyelid ambient shadow on sclera
        pts_sh = [px(eu - rx * 0.96, ev + ry * 0.25)]
        for k in range(21):
            ang = math.pi * k / 20.0
            pts_sh.append(px(eu + rx * math.cos(ang), ev + ry * math.sin(ang) * 1.08))
        pts_sh.append(px(eu + rx * 0.96, ev + ry * 0.18))
        draw.polygon(pts_sh, fill=(208, 206, 222, 165))

        # Large luminous jewel-like iris
        iu = eu - side * 0.005
        iv = ev + 0.002
        irx = 0.038 if is_boy else 0.046
        iry = 0.038 if is_boy else 0.046
        x0, y0 = px(iu - irx, iv + iry)
        x1, y1 = px(iu + irx, iv - iry)
        draw.ellipse([x0, y0, x1, y1], fill=(34, 20, 17, 255))

        ix0, iy0 = px(iu - irx * 0.85, iv + iry * 0.84)
        ix1, iy1 = px(iu + irx * 0.85, iv - iry * 0.86)
        draw.ellipse([ix0, iy0, ix1, iy1], fill=(78, 44, 30, 255))

        cx0, cy0 = px(iu - irx * 0.66, iv - iry * 0.04)
        cx1, cy1 = px(iu + irx * 0.66, iv - iry * 0.78)
        draw.ellipse([cx0, cy0, cx1, cy1], fill=(156, 102, 64, 185))

        prx, pry = irx * 0.44, iry * 0.46
        draw.ellipse([*px(iu - prx, iv + pry), *px(iu + prx, iv - pry)], fill=(20, 12, 12, 255))
        draw.pieslice([x0, y0, x1, y1], start=195, end=345, fill=(26, 15, 15, 138))

        # Double specular catchlights
        draw.ellipse([*px(iu - irx * 0.46, iv + iry * 0.56), *px(iu - irx * 0.10, iv + iry * 0.20)], fill=(255, 255, 255, 250))
        draw.ellipse([*px(iu + irx * 0.24, iv - iry * 0.26), *px(iu + irx * 0.43, iv - iry * 0.45)], fill=(255, 250, 244, 215))

        # Tapered upper eyeliner + subtle winged lashes
        curve_top = []
        for k in range(25):
            t = k / 24.0
            uu = eu + side * (-rx * 0.96 + t * (rx * 2.18))
            arc = math.sin(min(1.0, t / 0.92) * math.pi)
            vv = ev + ry * (1.10 * arc + 0.04)
            if t > 0.92:
                vv = ev + ry * 0.18 + (t - 0.92) * ry * 1.8
            curve_top.append(px(uu, vv))
        draw.line(curve_top, fill=(24, 16, 16, 255), width=int(round((9 if is_boy else 12) * scale)))

        if not is_boy:
            # Fine outer eyelash wisps
            for wi in range(3):
                t_w = 0.78 + wi * 0.07
                uu0 = eu + side * (-rx * 0.96 + t_w * (rx * 2.18))
                vv0 = ev + ry * (1.10 * math.sin(min(1.0, t_w / 0.92) * math.pi) + 0.04)
                draw.line([px(uu0, vv0), px(uu0 + side * 0.011, vv0 + 0.010)], fill=(24, 16, 16, 235), width=int(round(3.5 * scale)))

        crease = [px(eu + side * (-rx * 0.80 + (k / 14.0) * rx * 1.78), ev + ry * (1.28 * math.sin((k / 14.0) * math.pi) + 0.26)) for k in range(15)]
        draw.line(crease, fill=(174, 126, 110, 165), width=int(round(3 * scale)))

        lower = [px(eu + side * (-rx * 0.68 + (k / 12.0) * rx * 1.46), ev - ry * (0.86 * math.sin((k / 12.0) * math.pi))) for k in range(13)]
        draw.line(lower, fill=(92, 62, 54, 155), width=int(round(4 * scale)))

        brow = [px(eu + side * (-rx * 0.88 + (k / 14.0) * rx * 1.98), ev + ry * (1.92 if not is_boy else 1.72) + 0.012 * math.sin((k / 14.0) * math.pi * 0.88)) for k in range(15)]
        draw.line(brow, fill=(42, 28, 24, 235), width=int(round((10 if is_boy else 8) * scale)))

    img = img.filter(ImageFilter.GaussianBlur(radius=0.5))
    img.save(path, "PNG")


def make_student_complexion(path: Path, is_boy: bool) -> None:
    """Original, front-projected features in metres, shared with the school head sculpt."""
    size = 768
    row, col = np.mgrid[:size, :size].astype(np.float32)
    x, z = (0.5 - col / size) * 0.205, (0.495 - row / size) * 0.220
    rgb = np.empty((size, size, 3), dtype=np.float32)
    rgb[:] = (201, 155, 126) if is_boy else (220, 179, 154)

    def blend(color, coverage):
        rgb[:] += (np.asarray(color, dtype=np.float32) - rgb) * _clamp01(coverage)[:, :, None]

    def soft(dx, dz, width, height):
        return np.exp(-((dx / width) ** 2 + (dz / height) ** 2))

    # Warmth around cheeks, nose, lower lip and chin. No photographed face is used.
    blend((177, 95, 80), 0.32 * soft(abs(x) - 0.044, z + 0.032, 0.026, 0.019))
    blend((130, 74, 62), 0.44 * soft(abs(x) - 0.009, z + 0.033, 0.004, 0.002))
    blend((157, 104, 85), 0.40 * soft(x, z + 0.036, 0.014, 0.003))
    blend((255, 219, 179), 0.18 * soft(x, z + 0.019, 0.005, 0.018))
    width = 0.023 if is_boy else 0.021
    lip_line = z + 0.055 - 0.002 * (x / width) ** 2
    blend((153, 74, 69), 0.68 * soft(x, lip_line, width, 0.006))
    blend((70, 39, 33), 0.86 * soft(x, lip_line, width * 0.93, 0.0009))
    blend((144, 90, 74), 0.32 * soft(x, z + 0.064, 0.016, 0.003))

    # 28 mm almond-shaped eyes, with a partially occluded iris rather than an outlined circle.
    dx = abs(x) - (0.032 if is_boy else 0.031)
    dz = z + 0.006 - dx * 0.065
    arc = _clamp01(1.0 - (dx / 0.014) ** 2)
    upper = (0.0048 if is_boy else 0.0055) * arc
    lower = -0.0039 * arc
    blend((115, 73, 56), 0.35 * soft(dx, dz - 0.004, 0.021, 0.010))
    opening = _clamp01((upper - dz) * 2600) * _clamp01((dz - lower) * 2600)
    blend((211, 203, 192), opening)
    radius = np.hypot(dx, dz - 0.0005)
    blend((60, 41, 32), opening * _clamp01((0.0061 - radius) * 3000))
    blend((24, 21, 21), opening * _clamp01((0.0032 - radius) * 3000))
    blend((224, 216, 201), 0.7 * opening * soft(dx + 0.002, dz - 0.002, 0.0007, 0.0007))
    blend((54, 36, 31), 0.9 * soft(dx, dz - upper, 0.014, 0.001))
    blend((95, 63, 51), 0.48 * soft(dx, dz - upper - 0.0028, 0.013, 0.0007))
    blend((125, 82, 67), 0.4 * soft(dx, dz - lower, 0.013, 0.0009))
    arch = 0.015 + 0.003 * np.cos((dx - 0.005) * 115) - dx * 0.10
    brow = soft(dx, dz - arch, 0.020, 0.0031 if is_boy else 0.0023)
    blend((33, 27, 25), 0.98 * brow * (0.94 + 0.06 * np.sin(4200 * (x + dz))))
    rng = np.random.default_rng(31 if is_boy else 17)
    rgb += rng.normal(0.0, 1.05, size=(size, size, 1)).astype(np.float32)
    Image.fromarray(rgb.clip(0, 255).astype(np.uint8)).save(path, 'PNG')


def make_hair_texture(path: Path) -> None:
    w = h = 1024
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u = xx / w
    v = yy / h
    u = u+.004*np.sin(v*10+u*23)+.002*np.cos(v*21+u*43)
    strand = (
        np.sin(u * math.pi * 140.0) * 0.35
        + np.sin(u * math.pi * 310.0 + 1.3) * 0.25
        + np.cos(u * math.pi * 560.0 + 0.5) * 0.20
    )
    sheen = np.exp(-(((v - 0.34) / 0.11) ** 2)) * (0.55 + 0.30 * strand)
    base_r = 26.0 + strand * 5.0 + sheen * 18.0
    base_g = 21.0 + strand * 4.5 + sheen * 14.0
    base_b = 24.0 + strand * 4.0 + sheen * 12.0
    rgb = np.stack([base_r, base_g, base_b], axis=-1).clip(0, 255).astype(np.uint8)
    Image.fromarray(rgb, "RGB").save(path, "PNG")


def make_languang_winter_uniform(path: Path, is_boy: bool = False) -> None:
    w = h = 1024
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u = xx / w
    v = 1.0 - (yy / h)
    weave = (np.sin(u * math.pi * 320.0) * np.sin(v * math.pi * 320.0)) * 3.5

    def aa_step(edge: np.ndarray, width: float = 0.0032) -> np.ndarray:
        t = _clamp01(edge / width + 0.5)
        return t * t * (3.0 - 2.0 * t)

    r = np.full((h, w), 28.0, dtype=np.float32) + weave
    g = np.full((h, w), 39.0, dtype=np.float32) + weave
    b = np.full((h, w), 59.0, dtype=np.float32) + weave

    du_sym = np.minimum(np.abs(u - 0.50), np.minimum(u, 1.0 - u))
    apex = 0.50 if is_boy else 0.54
    v_line = apex + 0.31 * _clamp01(du_sym / 0.24)
    white_cov = aa_step(v - v_line, 0.0038) * aa_step(0.90 - v, 0.0030)
    v_yellow_lo = 0.80 + 0.04 * (du_sym / 0.25)
    yellow_cov = aa_step(v - v_yellow_lo, 0.0035) * aa_step(0.91 - v, 0.0030) * aa_step(du_sym - 0.140, 0.0035)

    r = r * (1.0 - white_cov) + (236.0 + weave * 0.5) * white_cov
    g = g * (1.0 - white_cov) + (238.0 + weave * 0.5) * white_cov
    b = b * (1.0 - white_cov) + (242.0 + weave * 0.5) * white_cov

    r = r * (1.0 - yellow_cov) + (234.0 + weave * 0.4) * yellow_cov
    g = g * (1.0 - yellow_cov) + (190.0 + weave * 0.4) * yellow_cov
    b = b * (1.0 - yellow_cov) + (54.0 + weave * 0.4) * yellow_cov

    collar_cov = aa_step(v - 0.90, 0.0032)
    r = r * (1.0 - collar_cov) + (22.0 + weave * 0.4) * collar_cov
    g = g * (1.0 - collar_cov) + (29.0 + weave * 0.4) * collar_cov
    b = b * (1.0 - collar_cov) + (44.0 + weave * 0.4) * collar_cov

    # Soft anti-aliased navy piping along the V-chevron seam
    piping_cov = np.exp(-((v - v_line) / 0.0052) ** 2) * 0.88
    r = r * (1.0 - piping_cov) + 18.0 * piping_cov
    g = g * (1.0 - piping_cov) + 24.0 * piping_cov
    b = b * (1.0 - piping_cov) + 38.0 * piping_cov

    zip_cov = aa_step(0.0085 - np.abs(u - 0.50), 0.0024) * aa_step(0.92 - v, 0.0028)
    r = r * (1.0 - zip_cov) + 186.0 * zip_cov
    g = g * (1.0 - zip_cov) + 192.0 * zip_cov
    b = b * (1.0 - zip_cov) + 200.0 * zip_cov

    hem_cov = aa_step(0.075 - v, 0.0032)
    r = r * (1.0 - hem_cov) + (20.0 + weave) * hem_cov
    g = g * (1.0 - hem_cov) + (28.0 + weave) * hem_cov
    b = b * (1.0 - hem_cov) + (44.0 + weave) * hem_cov

    rgb = np.stack([r, g, b], axis=-1).astype(np.float32)
    # Local bunching at the ribbed waistband, seam shadow along the V-yoke, and soft draped back/shoulder folds
    ripple = np.sin(55 * v + 3.6 * np.sin(18 * u) + 0.8 * np.sin(35 * u))
    creases = np.exp(-((v - 0.19) / 0.14) ** 2) + 0.55 * np.exp(-((v - 0.64) / 0.19) ** 2)
    drape = np.sin(u * math.tau * 7.0 + 1.3 * np.sin(v * 9.0)) * np.exp(-((v - 0.48) / 0.28) ** 2)
    seam_sh = 1.0 - 0.07 * np.exp(-((v - v_line) / 0.011) ** 2)
    relief = (1.0 + (0.12 * ripple - 0.05 * np.cos(113 * v + 15 * u)) * creases + 0.045 * drape) * seam_sh
    rgb = np.clip(rgb * relief[..., None] * 0.84, 0, 217).astype(np.uint8)
    img = Image.fromarray(rgb, "RGB").filter(ImageFilter.GaussianBlur(radius=0.4))
    draw = ImageDraw.Draw(img, "RGBA")
    cx, cy = 0.578 * w, (1.0 - 0.695) * h
    draw.ellipse([cx - 24, cy - 24, cx + 24, cy + 24], fill=(28, 42, 74, 255), outline=(218, 180, 74, 255), width=3)
    draw.ellipse([cx - 12, cy - 12, cx + 12, cy + 12], fill=(238, 240, 246, 245))
    draw.ellipse([cx - 6, cy - 6, cx + 6, cy + 6], fill=(195, 42, 54, 255))
    img.save(path, "PNG")


def make_jk_sailor_uniform(path: Path) -> None:
    w = h = 1024
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u = xx / w
    v = 1.0 - (yy / h)
    weave = (np.sin(u * math.pi * 340.0) * np.sin(v * math.pi * 340.0)) * 3.0

    r = np.full((h, w), 25.0, dtype=np.float32) + weave
    g = np.full((h, w), 33.0, dtype=np.float32) + weave
    b = np.full((h, w), 51.0, dtype=np.float32) + weave

    du_back = np.minimum(u, 1.0 - u)
    in_back_collar = (du_back <= 0.24) & (v >= 0.64)
    du_front = np.abs(u - 0.50)
    front_v_lo = 0.56 + 1.48 * du_front
    in_front_collar = (du_front <= 0.22) & (v >= front_v_lo)
    in_collar = in_back_collar | in_front_collar

    r = np.where(in_collar, 246.0 + weave * 0.4, r)
    g = np.where(in_collar, 242.0 + weave * 0.4, g)
    b = np.where(in_collar, 232.0 + weave * 0.4, b)

    back_s1 = (du_back <= 0.232) & (v >= 0.652) & (v <= 0.666)
    back_s2 = (du_back <= 0.214) & (v >= 0.680) & (v <= 0.694)
    back_edge1 = (du_back >= 0.220) & (du_back <= 0.234) & (v >= 0.652)
    back_edge2 = (du_back >= 0.198) & (du_back <= 0.212) & (v >= 0.680)
    front_s1 = (du_front <= 0.215) & (np.abs(v - (front_v_lo + 0.018)) <= 0.008)
    front_s2 = (du_front <= 0.195) & (np.abs(v - (front_v_lo + 0.044)) <= 0.008)

    crimson = back_s1 | back_s2 | back_edge1 | back_edge2 | front_s1 | front_s2
    r = np.where(crimson, 190.0, r)
    g = np.where(crimson, 36.0, g)
    b = np.where(crimson, 48.0, b)

    rgb = np.stack([r, g, b], axis=-1).clip(0, 255).astype(np.uint8)
    Image.fromarray(rgb, "RGB").save(path, "PNG")


def make_plush_cat_texture(path: Path) -> None:
    w = h = 512
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u = xx / w
    v = 1.0 - (yy / h)
    r = np.full((h, w), 246.0, dtype=np.float32)
    g = np.full((h, w), 245.0, dtype=np.float32)
    b = np.full((h, w), 248.0, dtype=np.float32)

    in_blue = (v > 0.56) & ((v > 0.72) | (u < 0.48 - (0.72 - v) * 0.9) | (u > 0.52 + (0.72 - v) * 0.9))
    r = np.where(in_blue, 96.0, r)
    g = np.where(in_blue, 148.0, g)
    b = np.where(in_blue, 212.0, b)

    rgb = np.stack([r, g, b], axis=-1).clip(0, 255).astype(np.uint8)
    img = Image.fromarray(rgb, "RGB")
    draw = ImageDraw.Draw(img, "RGBA")
    for sx in (-1, 1):
        cx = int((0.50 + sx * 0.13) * w)
        cy = int((1.0 - 0.45) * h)
        draw.ellipse([cx - 14, cy - 16, cx + 14, cy + 16], fill=(24, 24, 30, 255))
        draw.ellipse([cx - 6, cy - 10, cx - 1, cy - 5], fill=(255, 255, 255, 245))
        bx = int((0.50 + sx * 0.20) * w)
        by = int((1.0 - 0.36) * h)
        draw.ellipse([bx - 16, by - 9, bx + 16, by + 9], fill=(248, 168, 178, 170))
    mx, my = int(0.50 * w), int((1.0 - 0.34) * h)
    draw.arc([mx - 18, my - 6, mx, my + 12], start=0, end=170, fill=(38, 32, 34, 255), width=4)
    draw.arc([mx, my - 6, mx + 18, my + 12], start=10, end=180, fill=(38, 32, 34, 255), width=4)
    img.save(path, "PNG")


def make_track_pants_texture(path: Path) -> None:
    """512x512 cylindrical navy track pant fabric with crisp twin white stripes on outer seam (u=0.25 / u=0.75)."""
    w = h = 512
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u = xx / w
    v = 1.0 - (yy / h)
    weave = (np.sin(u * math.pi * 220.0) * np.sin(v * math.pi * 220.0)) * 2.8
    r = np.full((h, w), 24.0, dtype=np.float32) + weave
    g = np.full((h, w), 32.0, dtype=np.float32) + weave
    b = np.full((h, w), 52.0, dtype=np.float32) + weave
    # Outer hip seams sit at u=0.25 or u=0.75 in cylindrical projection
    s_l = np.minimum(np.abs(u - 0.235), np.abs(u - 0.265))
    s_r = np.minimum(np.abs(u - 0.735), np.abs(u - 0.765))
    stripe = (s_l < 0.011) | (s_r < 0.011)
    r = np.where(stripe, 169.0, r)
    g = np.where(stripe, 177.0, g)
    b = np.where(stripe, 184.0, b)
    rgb = np.stack([r, g, b], axis=-1).clip(0, 255).astype(np.uint8)
    Image.fromarray(rgb, "RGB").save(path, "PNG")


def make_tommy_hawaiian_shirt(path: Path) -> None:
    """2048x2048 GTA Vice City iconic Tommy Vercetti turquoise Hawaiian palm-leaf shirt."""
    w = h = 2048
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u = xx / w
    v = 1.0 - (yy / h)
    weave = (np.sin(u * math.pi * 420.0) * np.sin(v * math.pi * 420.0)) * 3.0

    # Vice City vibrant coastal teal base
    r = np.full((h, w), 28.0, dtype=np.float32) + weave
    g = np.full((h, w), 162.0, dtype=np.float32) + weave
    b = np.full((h, w), 192.0, dtype=np.float32) + weave

    # Open V-neck collar revealing skin/chest triangle at front center (u=0.50, v>0.64)
    du = np.abs(u - 0.50)
    open_v = (du < (v - 0.62) * 0.34) & (v > 0.62)
    r = np.where(open_v, 232.0, r)
    g = np.where(open_v, 198.0, g)
    b = np.where(open_v, 174.0, b)

    # Lapel collar border highlight
    lapel = (np.abs(du - (v - 0.60) * 0.36) < 0.018) & (v > 0.60) & (~open_v)
    r = np.where(lapel, 44.0, r)
    g = np.where(lapel, 188.0, g)
    b = np.where(lapel, 214.0, b)

    rgb = np.stack([r, g, b], axis=-1).clip(0, 255).astype(np.uint8)
    img = Image.fromarray(rgb, "RGB")
    draw = ImageDraw.Draw(img, "RGBA")

    # Draw stylized deep-navy & crisp-white tropical palm fronds scattered in a clean repeating pattern
    rng = np.random.default_rng(1986)
    for _ in range(38):
        cx = float(rng.uniform(0.05, 0.95)) * w
        cy = float(rng.uniform(0.08, 0.90)) * h
        if abs(cx / w - 0.50) < 0.08 and cy / h < 0.38:
            continue
        pal_col = (14, 58, 92, 220) if rng.random() < 0.62 else (238, 248, 252, 210)
        sz = float(rng.uniform(75.0, 125.0))
        base_ang = float(rng.uniform(0, math.tau))
        for fi in range(7):
            ang = base_ang + (fi - 3) * 0.38
            ex = cx + math.cos(ang) * sz
            ey = cy + math.sin(ang) * sz
            px_l = cx + math.cos(ang + 1.57) * 14.0
            py_l = cy + math.sin(ang + 1.57) * 14.0
            px_r = cx + math.cos(ang - 1.57) * 14.0
            py_r = cy + math.sin(ang - 1.57) * 14.0
            draw.polygon([(cx, cy), (px_l, py_l), (ex, ey), (px_r, py_r)], fill=pal_col)

    # Center placket buttons below V-neck
    for bv in (0.56, 0.44, 0.32, 0.20):
        bx = 0.50 * w
        by = (1.0 - bv) * h
        draw.ellipse([bx - 10, by - 10, bx + 10, by + 10], fill=(240, 236, 224, 255), outline=(36, 98, 120, 255), width=2)

    img.save(path, "PNG")


def make_denim_jeans_texture(path: Path) -> None:
    """512x512 classic blue denim weave texture."""
    w = h = 512
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u = xx / w
    v = 1.0 - (yy / h)
    twill = np.sin((u + v) * math.pi * 240.0) * 5.0
    r = np.full((h, w), 36.0, dtype=np.float32) + twill
    g = np.full((h, w), 62.0, dtype=np.float32) + twill
    b = np.full((h, w), 108.0, dtype=np.float32) + twill
    seam = (np.abs(u - 0.25) < 0.008) | (np.abs(u - 0.75) < 0.008)
    r = np.where(seam, 54.0, r)
    g = np.where(seam, 84.0, g)
    b = np.where(seam, 136.0, b)
    rgb = np.stack([r, g, b], axis=-1).clip(0, 255).astype(np.uint8)
    Image.fromarray(rgb, "RGB").save(path, "PNG")


def make_license_plate(path: Path) -> None:
    w, h = 512, 160
    im = Image.new("RGB", (w, h), (18, 66, 152))
    draw = ImageDraw.Draw(im)
    draw.rectangle([8, 8, w - 9, h - 9], outline=(242, 246, 252), width=6)
    draw.text((w / 2, h / 2), "陕E · LG2008", font=_find_font(62), fill=(246, 248, 255), anchor="mm")
    im.save(path, "PNG")


def main() -> None:
    make_face_texture(OUT_DIR / "face_girl.png", is_boy=False)
    make_face_texture(OUT_DIR / "face_boy.png", is_boy=True)
    make_student_complexion(OUT_DIR / "student_girl.png", False)
    make_student_complexion(OUT_DIR / "student_boy.png", True)
    make_hair_texture(OUT_DIR / "hair_strand.png")
    make_languang_winter_uniform(OUT_DIR / "uniform_languang_winter.png", is_boy=False)
    make_languang_winter_uniform(OUT_DIR / "uniform_boy_languang.png", is_boy=True)
    make_track_pants_texture(OUT_DIR / "pants_languang.png")
    make_jk_sailor_uniform(OUT_DIR / "uniform_jk_sailor.png")
    make_plush_cat_texture(OUT_DIR / "plush_cat.png")
    make_tommy_hawaiian_shirt(OUT_DIR / "tex_tommy_shirt.png")
    make_denim_jeans_texture(OUT_DIR / "pants_denim.png")
    make_license_plate(OUT_DIR / "license_plate.png")
    print(f"Generated 13 HD character & plate textures in {OUT_DIR}")


if __name__ == "__main__":
    main()
