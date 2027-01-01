"""Original student portrait, cloth, school insignia and vehicle plate maps.

Usage: python gen_character_textures.py <out_dir>
Portrait coordinates match the Godot eyelid shader. All graphics are drawn here.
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


def make_student_complexion(path: Path, is_boy: bool) -> None:
    """Paint in millimetres from the head centre, matching Head_Face's planar UVs."""
    size = 768
    row, col = np.mgrid[:size, :size].astype(np.float32)
    x = (0.5 - (col + .5) / size) * 205
    z = (0.495 - (row + .5) / size) * 220
    rgb = np.empty((size, size, 3), dtype=np.float32)
    rgb[:] = (223, 172, 139) if is_boy else (238, 189, 161)

    def blend(color, coverage):
        rgb[:] += (np.asarray(color, dtype=np.float32) - rgb) * _clamp01(coverage)[:, :, None]

    def soft(dx, dz, width, height):
        return np.exp(-((dx / width) ** 2 + (dz / height) ** 2))

    # Low contrast modelling: most shadows should still come from the scene lights.
    a = abs(x)
    blend((255, 216, 177), .28 * soft(x, z + 12, 57, 78))
    blend((238, 118, 106), (.24 if is_boy else .34) * soft(a - 46, z + 27, 23, 14))
    blend((218, 127, 105), .26 * soft(x, z + 30, 12, 7))
    blend((144, 68, 52), .38 * soft(a - 6.1, z + 33.1, 2.9, 1.2))
    blend((153, 78, 74), .16 * soft(x, z + 34, 10, 2.8))
    blend((173, 94, 65), .15 * soft(x, z + 43, 2.5, 5.5))
    blend((251, 211, 178), .23 * soft(x, z + 74, 22, 11))
    blend((165, 86, 64), .14 * soft(a - 55, z + 59, 18, 24))
    blend((149, 82, 59), .16 * soft(a - 46, z - 46, 46, 24))
    if is_boy:
        # Broken, low-contrast freckles high on the cheeks.
        for px, pz in ((42, 20), (47, 23), (55, 19), (-43, 24), (-52, 22), (-49, 18)):
            blend((133, 70, 44), .30 * soft(x - px, z + pz, .85, .74))
    blend((255, 233, 205), .34 * soft(x, z + 24, 4, 8))

    # Closed smile with tapered corners, a softly lit lower lip and a shallow cupid's bow.
    t = x / (23 if is_boy else 21.5)
    smile = 3.1 if is_boy else 3.8
    seam = z + 54 - smile * t**2 + .72 * t
    volume = _clamp01(1 - t*t)
    top = seam - 1.5 - 1.05 * np.exp(-((a - 5) / 4)**2)
    tint = .48 if is_boy else .64
    blend((182, 78, 69), tint * volume * np.exp(-(top / 2.6)**2))
    blend((222, 107, 95), tint * volume * np.exp(-((seam + 2.4) / 3.3)**2))
    blend((255, 207, 175), .50 * soft(x, seam + 3, 9, 1.2))
    blend((95, 38, 36), .91 * np.exp(-(seam / 1.08)**2) * _clamp01((1.06 - abs(t)) * 6))
    blend((138, 62, 51), .55 * soft(abs(t) - .96, seam, .10, 1.65))
    blend((161, 95, 76), .22 * soft(x, z + 62, 13, 2.6))

    # Both lids clip the same iris. Keep a little iris behind each lid even at
    # the centre so there is never a ring of white around a staring pupil.
    dx = a - (32 if is_boy else 31)
    dz = z + 6
    s = dx / (15.7 if is_boy else 16.8)
    arc = _clamp01(1 - s*s)**.78
    upper = (6.6 if is_boy else 7.65) * arc + .98 * s + .55 * s * arc
    lower = -(5.0 if is_boy else 5.65) * arc + .98 * s
    end = _clamp01((1.05 - abs(s)) * 7)
    blend((168, 92, 76), .29 * soft(dx, dz - 6, 19, 8))
    blend((189, 94, 78), .19 * soft(dx, dz + 6, 16, 5))
    opening = _clamp01((upper - dz) * 2.4) * _clamp01((dz - lower) * 2.4) * end
    blend((248, 243, 236), opening)
    blend((146, 124, 140), .52 * opening * np.exp(-((dz - upper) / 4.8)**2))
    blend((222, 146, 129), .64 * opening * soft(s + .92, dz + 1, .19, 3.1))

    # Warm translucent lower iris with short radial fibres and a dark limbal ring.
    ix = x - np.sign(x) * (31.4 if is_boy else 30.4)
    r = 7.75 if is_boy else 8.7
    rho = np.hypot(ix, dz - .6) / r
    angle = np.arctan2(dz - .6, ix)
    fibres = .09 * np.cos(33 * angle + 7 * rho) + .06 * np.sin(58 * angle - rho)
    iris = opening * _clamp01((1 - rho) * 18)
    blend((42, 28, 34), iris)
    warmth = _clamp01(.46 - dz / r + fibres) * _clamp01((.94 - rho) * 6)
    blend((160, 92, 45) if is_boy else (155, 83, 49), iris * warmth)
    blend((232, 164, 85), .45 * iris * soft(ix + 1, dz + 4.8, 4.2, 1.3))
    blend((26, 22, 32), iris * _clamp01((.56 - rho) * 18))
    blend((64, 52, 68), .50 * iris * soft(ix, dz - 3, 9, 2.7))
    blend((255, 252, 245), iris * 1.7 * soft(ix - 2.8, dz - 2.65, 1.80, 1.54))
    blend((255, 235, 186), iris * 1.2 * soft(ix + 4.0, dz + 2.6, .87, .87))

    # Let lashes taper into the outside corner. Their ends stay within the blink mask.
    thickness = 1.15 + .66 * arc + .44 * s
    blend((51, 32, 33), end * np.exp(-((dz - upper) / thickness)**2))
    blend((84, 49, 46), .84 * soft(dx - 15, dz - 2.4 - (dx - 15) * .32, 2.7, .98))
    blend((129, 71, 59), .50 * arc * np.exp(-((dz - upper - 3.5) / .74)**2))
    blend((118, 67, 55), (.54 + .2*s) * end * np.exp(-((dz - lower) / .78)**2))
    blend((255, 220, 186), .54 * arc * np.exp(-((dz - lower + 1.6) / 1.2)**2))

    # Soft brow heads and narrow tails, clear of the upper rims of the glasses.
    b = (dx - 1) / 20
    arch = (19 if is_boy else 20.5) + (2.1 if is_boy else 3.1) * np.cos((b - .14) * 2.1)
    arch -= b * (0.55 if is_boy else 1.5) + .55 * np.sign(x)
    thickness = (2.8 if is_boy else 2.15) * _clamp01(1 - .38 * b - .26 * b**2) + .35
    brow = _clamp01((1.08 - abs(b)) * 4) * np.exp(-((dz - arch) / thickness)**2)
    hairline = np.sin(5 * (a - .48 * dz) + 1.2 * np.sin(a * 1.2))
    blend((57, 37, 36), brow * (.90 + .10 * hairline))
    Image.fromarray(rgb.clip(0, 255).astype(np.uint8)).save(path, 'PNG')


def make_hair_texture(path: Path) -> None:
    w = h = 1024
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u = xx / w
    v = yy / h
    # Periodic grain along the scalp and the swept lock UVs, including the rear seam.
    u += .006 * np.sin(v * 8 + math.tau * u * 3) + .002 * np.cos(v * 21 + math.tau * u * 7)
    phase = math.tau * u
    strand = .48 * np.sin(71 * phase) + .30 * np.sin(157 * phase + 1.3) + .22 * np.cos(265 * phase)
    lock = .62 * np.sin(15 * phase + v * 6) + .38 * np.cos(29 * phase - v * 4)
    sheen = np.exp(-((v - .26 - .023 * lock) / .093)**2)
    sheen += .54 * np.exp(-((v - .61 - .035 * lock) / .15)**2)
    value = 11 * strand + 9 * lock + 18 * sheen * (.79 + .44 * strand)
    base_r = 44 + value
    base_g = 34 + .85 * value
    base_b = 39 + .93 * value
    rgb = np.stack([base_r, base_g, base_b], axis=-1).clip(0, 255).astype(np.uint8)
    Image.fromarray(rgb).save(path, "PNG")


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
    apex = 0.41 if is_boy else 0.43
    v_line = apex + 0.22 * _clamp01(du_sym / 0.24)
    white_cov = aa_step(v - v_line, 0.0038) * aa_step(0.90 - v, 0.0030)
    v_yellow_lo = 0.74 + 0.035 * (du_sym / 0.25)
    yellow_cov = aa_step(v - v_yellow_lo, 0.0035) * aa_step(0.91 - v, 0.0030) * aa_step(du_sym - 0.120, 0.0035)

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
    zip_teeth = (np.abs(u - .5) < .004) & (v < .92)
    relief[zip_teeth] *= .81 + .15 * np.cos(v[zip_teeth] * math.tau * 108)
    hem = v < .075
    relief[hem] *= .92 + .08 * np.sin(u[hem] * math.tau * 180)
    rgb = np.clip(rgb * relief[..., None] * 0.93, 0, 238).astype(np.uint8)
    img = Image.fromarray(rgb).filter(ImageFilter.GaussianBlur(radius=0.4))
    # Compensate for the cylindrical projection at the left chest.
    patch = sunrise_patch().resize((56, 78), Image.Resampling.LANCZOS)
    img.paste(patch, (562, 278), patch)
    img.save(path, "PNG")


def sunrise_patch():
    """Two open pages below a rising sun, shared by the jacket and school satchel."""
    patch = Image.new("RGBA", (256, 256))
    draw = ImageDraw.Draw(patch)
    gold = (244, 188, 64)
    draw.ellipse((1, 1, 254, 254), fill=(30, 58, 99), outline=gold, width=12)
    draw.ellipse((23, 23, 232, 232), outline=(133, 174, 198), width=4)
    draw.ellipse((88, 62, 168, 142), fill=gold)
    for side in (-1, 1):
        for offset, color in ((17, (90, 185, 212)), (0, (246, 241, 224))):
            page = [(4, 144), (32, 124), (77, 115), (77, 149), (33, 156), (4, 173)]
            draw.polygon([(128 + side * x, y + offset) for x, y in page], fill=color)
    return patch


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
    front_v_lo = 0.63 + 1.29 * du_front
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

    # Cloth pulls diagonally towards the waist and gathers beneath the collar.
    fold = np.sin(math.tau * u * 11 + 2.5 * np.cos(v * 8))
    gather = np.cos(v * 52 + np.sin(u * math.tau * 6) * 3) * np.exp(-((v - .21) / .17)**2)
    dye = 1 + .068 * fold + .09 * gather - .12 * np.exp(-((v - front_v_lo) / .012)**2)
    rgb = np.stack([r, g, b], axis=-1) * dye[..., None]
    Image.fromarray(rgb.clip(0, 255).astype(np.uint8)).save(path, "PNG")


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
    Image.fromarray(rgb).save(path, "PNG")


def make_campus_print(path: Path) -> None:
    """Paper gliders on cotton with a piped collar and button placket."""
    img = Image.new("RGB", (1024, 1024), (103, 74, 96))
    draw = ImageDraw.Draw(img)
    for row in range(8):
        for col in range(8):
            cx = col * 128 + 42 + 40 * (row % 2)
            cy = row * 128 + 64
            side = 1 if (col + row) % 2 else -1
            for points, color in (([(-33, -6), (35, -23), (-11, 6)], (251, 217, 151)),
                                  ([(-8, 10), (35, -23), (7, 27)], (223, 183, 155)),
                                  ([(-8, 10), (-9, 25), (0, 18)], (53, 44, 77))):
                draw.polygon([(cx + side * x, cy + y) for x, y in points], fill=color)
    draw.rectangle((498, 0, 526, 1024), fill=(88, 59, 83))
    draw.rectangle((0, 0, 1024, 122), fill=(64, 49, 72))
    for cy in range(185, 1000, 145):
        draw.ellipse((505, cy - 9, 519, cy + 9), fill=(246, 232, 206))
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
    Image.fromarray(rgb).save(path, "PNG")


def make_license_plate(path: Path) -> None:
    w, h = 512, 160
    im = Image.new("RGB", (w, h), (18, 66, 152))
    draw = ImageDraw.Draw(im)
    draw.rectangle([8, 8, w - 9, h - 9], outline=(242, 246, 252), width=6)
    draw.text((w / 2, h / 2), "陕E · LG2008", font=_find_font(62), fill=(246, 248, 255), anchor="mm")
    im.save(path, "PNG")


def main() -> None:
    make_student_complexion(OUT_DIR / "student_girl.png", False)
    make_student_complexion(OUT_DIR / "student_boy.png", True)
    make_hair_texture(OUT_DIR / "hair_strand.png")
    make_languang_winter_uniform(OUT_DIR / "uniform_languang_winter.png", is_boy=False)
    make_languang_winter_uniform(OUT_DIR / "uniform_boy_languang.png", is_boy=True)
    make_track_pants_texture(OUT_DIR / "pants_languang.png")
    make_jk_sailor_uniform(OUT_DIR / "uniform_jk_sailor.png")
    sunrise_patch().convert("RGB").save(OUT_DIR / "sunrise_patch.png")
    make_campus_print(OUT_DIR / "campus_print.png")
    make_denim_jeans_texture(OUT_DIR / "pants_denim.png")
    make_license_plate(OUT_DIR / "license_plate.png")
    print(f"Generated 11 character and plate textures in {OUT_DIR}")


if __name__ == "__main__":
    main()
