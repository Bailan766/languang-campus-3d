"""Pre-generate documentary-calibrated PBR texture variants & crisp CJK campus signage PNGs.
Runs in standard Python 3 (with Pillow) before Blender 4.2 LTS headless build so every Blender
Principled BSDF material uses direct glTF-2.0-compliant Image Texture links!

v4.0.0 Additions (matched to Douyin 富平蓝光中学 real-world footage):
  - gate_monument.png: curved dark-slate '蓝光中学 (2008)' gold monument lettering
  - portico_ethos.png: Main portico dark entablature '严谨 · 求实 · 勤奋 · 创新'
  - classroom_chalkboard.png: dark-green chalkboard with chalk math/physics notes
  - classroom_slogan.png: red banner '“懂、会做” 追求 “学精、用活、善成”'
  - interior_room_atlas.png: 2x2 lit interior classroom atlas for night self-study glow & parallax
"""
import gzip
import sys
import zipfile
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageEnhance

if len(sys.argv) < 3:
    raise SystemExit('Usage: python3 gen_signs.py <payload_dir> <tex_work_dir>')

PAYLOAD = Path(sys.argv[1]).resolve()
TEX_WORK = Path(sys.argv[2]).resolve()
TEX_WORK.mkdir(parents=True, exist_ok=True)


def find_cjk_font():
    candidates = [
        '/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc',
        '/usr/share/fonts/noto-cjk/NotoSansCJK-Bold.ttc',
        '/usr/share/fonts/truetype/noto/NotoSansCJK-Bold.ttc',
        '/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc',
        '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',
        'C:/Windows/Fonts/msyhbd.ttc',
    ]
    for c in candidates:
        if Path(c).is_file():
            return c
    return None


FONT_PATH = find_cjk_font()
print('Using font:', FONT_PATH)


def load_font(size):
    if FONT_PATH:
        for idx in (0, 2):
            try:
                return ImageFont.truetype(FONT_PATH, size, index=idx)
            except Exception:
                pass
        try:
            return ImageFont.truetype(FONT_PATH, size)
        except Exception:
            pass
    return ImageFont.load_default()


def tint_image(src_path, dst_path, rgb_mul, sat=0.88, bright=1.0):
    im = Image.open(src_path).convert('RGB')
    if sat != 1.0:
        im = ImageEnhance.Color(im).enhance(sat)
    if bright != 1.0:
        im = ImageEnhance.Brightness(im).enhance(bright)
    r, g, b = im.split()
    r = r.point(lambda v: min(255, int(v * rgb_mul[0])))
    g = g.point(lambda v: min(255, int(v * rgb_mul[1])))
    b = b.point(lambda v: min(255, int(v * rgb_mul[2])))
    Image.merge('RGB', (r, g, b)).save(dst_path)


def save_text_png(path, text, w=1200, h=180, fill=(214, 178, 98, 255), stroke=(78, 52, 16, 255),
                  bg=(0, 0, 0, 0), font_size=88, vertical=False):
    im = Image.new('RGBA', (w, h), bg)
    draw = ImageDraw.Draw(im)
    font = load_font(font_size)
    chars = list(text)
    if vertical:
        step = (h - 32) / max(1, len(chars))
        for i, ch in enumerate(chars):
            cy = 16 + step * (i + 0.5)
            draw.text((w / 2, cy), ch, font=font, fill=fill, anchor='mm', stroke_width=4, stroke_fill=stroke)
    else:
        step = (w - 60) / max(1, len(chars))
        for i, ch in enumerate(chars):
            cx = 30 + step * (i + 0.5)
            draw.text((cx, h / 2), ch, font=font, fill=fill, anchor='mm', stroke_width=4, stroke_fill=stroke)
    im.save(path)


def save_banner_png(path, text, bg=(178, 34, 32, 255), fg=(246, 228, 172, 255), border=(228, 190, 108, 255),
                    w=1024, h=128, font_size=46):
    im = Image.new('RGBA', (w, h), bg)
    draw = ImageDraw.Draw(im)
    draw.rectangle([6, 6, w - 7, h - 7], outline=border, width=5)
    draw.text((w / 2, h / 2), text, font=load_font(font_size), fill=fg, anchor='mm')
    im.save(path)


def save_sanzijing_png(path):
    w, h = 768, 512
    im = Image.new('RGBA', (w, h), (186, 44, 42, 255))
    draw = ImageDraw.Draw(im)
    draw.rectangle([14, 14, w - 15, h - 15], outline=(232, 192, 118, 255), width=5)
    draw.rectangle([30, 30, w - 31, h - 31], fill=(238, 228, 206, 255), outline=(218, 174, 98, 255), width=3)
    f_title = load_font(42)
    f_body = load_font(20)
    for idx, ch in enumerate(['三', '字', '经']):
        cy = 155 + idx * 102
        draw.ellipse([w - 130, cy - 38, w - 54, cy + 38], fill=(186, 44, 42, 255), outline=(228, 184, 98, 255), width=3)
        draw.text((w - 92, cy), ch, font=f_title, fill=(246, 226, 176, 255), anchor='mm')
    cols = [
        '人之初性本善性相近习相远', '苟不教性乃迁教之道贵以专', '昔孟母择邻处子不学断机杼',
        '窦燕山有义方教五子名俱扬', '养不教父之过教不严师之惰', '子不学非所宜幼不学老何为',
        '玉不琢不成器人不学不知义', '为人子方少时亲师友习礼仪', '香九龄能温席孝于亲所当执',
        '融四岁能让梨弟于长宜先知', '首孝悌次见闻知某数识某文', '三才者天地人三光者日月星',
    ]
    for ci, col in enumerate(cols):
        x = w - 168 - ci * 44
        if x < 54:
            break
        for ri, ch in enumerate(col):
            draw.text((x, 68 + ri * 32), ch, font=f_body, fill=(38, 30, 26, 255), anchor='mm')
    im.save(path)


def save_blue_board_png(path, title, lines, w=512, h=240):
    im = Image.new('RGBA', (w, h), (22, 114, 178, 255))
    draw = ImageDraw.Draw(im)
    draw.rectangle([0, 0, w, 54], fill=(228, 240, 248, 255))
    draw.rectangle([0, 52, w, 58], fill=(14, 92, 150, 255))
    draw.rectangle([0, h - 34, w, h], fill=(14, 78, 128, 255))
    draw.text((w / 2, 27), title, font=load_font(28), fill=(18, 68, 108, 255), anchor='mm')
    f_line = load_font(22)
    for i, ln in enumerate(lines):
        draw.text((w / 2, 92 + i * 38), ln, font=f_line, fill=(246, 250, 255, 255), anchor='mm')
    draw.text((w / 2, h - 17), 'L A N G U A N G Z H O N G X U E', font=load_font(15), fill=(214, 236, 250, 255), anchor='mm')
    im.save(path)


def save_gate_monument_png(path):
    w, h = 1280, 280
    im = Image.new('RGBA', (w, h), (36, 42, 52, 255))
    draw = ImageDraw.Draw(im)
    draw.rectangle([0, 0, w - 1, h - 1], outline=(74, 82, 92, 255), width=8)
    draw.rectangle([16, 16, w - 17, h - 17], outline=(182, 150, 82, 255), width=2)
    f_main = load_font(128)
    chars = ['蓝', '光', '中', '学']
    for i, ch in enumerate(chars):
        cx = 230 + i * 240
        draw.text((cx, h // 2 - 8), ch, font=f_main, fill=(224, 186, 98, 255), anchor='mm',
                  stroke_width=4, stroke_fill=(96, 68, 22, 255))
    draw.text((w - 135, h - 42), '富平 · 2008', font=load_font(26), fill=(208, 174, 96, 255), anchor='mm')
    im.save(path)


def save_chalkboard_png(path):
    w, h = 1024, 384
    im = Image.new('RGBA', (w, h), (168, 172, 176, 255))
    draw = ImageDraw.Draw(im)
    draw.rectangle([16, 16, w - 17, h - 17], fill=(28, 64, 48, 255), outline=(120, 124, 128, 255), width=4)
    draw.line([(w // 2, 22), (w // 2, h - 22)], fill=(54, 92, 74, 255), width=3)
    draw.line([(20, h - 26), (w - 20, h - 26)], fill=(198, 200, 196, 255), width=6)

    f_hd = load_font(30)
    f_tx = load_font(22)
    draw.text((w * 0.25, 60), '高三（1）班 · 解析几何复习', font=f_hd, fill=(238, 242, 232, 240), anchor='mm')
    notes_l = [
        '1. 椭圆方程: x²/a² + y²/b² = 1  (a > b > 0)',
        '2. 离心率 e = c/a,  c² = a² - b²',
        '3. 焦点弦长 |AB| = 2ab² / (a² - c²cos²θ)',
        '4. 今日目标: 抓实日清 · 精讲多练 · 规范作答',
    ]
    for i, ln in enumerate(notes_l):
        draw.text((54, 125 + i * 52), ln, font=f_tx, fill=(224, 230, 220, 230), anchor='lm')

    draw.text((w * 0.75, 60), '晚自习安排 & 值日表', font=f_hd, fill=(244, 218, 148, 240), anchor='mm')
    notes_r = [
        '• 19:00 - 20:30  专题限时训练',
        '• 20:40 - 21:50  错题整理与互助答疑',
        '• 距离高考还有百日 · 全力以赴！',
    ]
    for i, ln in enumerate(notes_r):
        draw.text((w * 0.54, 132 + i * 56), ln, font=f_tx, fill=(230, 235, 226, 230), anchor='lm')
    # Chalk parabola sketch
    pts = [(int(w * 0.62 + i * 4), int(330 - 0.018 * ((i - 30) ** 2))) for i in range(61)]
    draw.line(pts, fill=(178, 226, 240, 220), width=3)
    im.save(path)


def save_interior_atlas_png(path):
    """1024x1024 (4x4 = 16 cells) detailed interior classroom/office/library atlas for Parallax Interior Mapping."""
    import random
    import numpy as np

    s = 1024
    cell = 256
    im = Image.new('RGB', (s, s), (40, 44, 52))
    draw = ImageDraw.Draw(im, 'RGBA')
    rng = random.Random(202604)

    # 16 cells across 4x4 grid: mix of warm tungsten, cool daylight, and dark unlit rooms
    modes = [
        'warm', 'cool', 'warm', 'dark',
        'cool', 'warm', 'dark', 'warm',
        'dark', 'cool', 'warm', 'dark',
        'cool', 'warm', 'dark', 'cool',
    ]

    for gy in range(4):
        for gx in range(4):
            idx = gy * 4 + gx
            mode = modes[idx]
            x0, y0 = gx * cell, gy * cell
            x1, y1 = x0 + cell, y0 + cell

            if mode == 'warm':
                ceil_c = (212, 198, 174)
                back_c = (224, 206, 178)
                side_c = (182, 162, 138)
                floor_c = (122, 102, 82)
                lamp_c = (255, 244, 214, 255)
                halo_c = (255, 224, 160, 72)
            elif mode == 'cool':
                ceil_c = (206, 214, 222)
                back_c = (214, 222, 230)
                side_c = (172, 182, 194)
                floor_c = (112, 118, 126)
                lamp_c = (244, 250, 255, 255)
                halo_c = (200, 228, 255, 64)
            else:  # dark / unlit room
                ceil_c = (62, 68, 82)
                back_c = (52, 58, 72)
                side_c = (38, 44, 56)
                floor_c = (30, 34, 44)
                lamp_c = (94, 102, 116, 255)
                halo_c = (60, 70, 88, 24)

            # Back wall + recessed perspective ceiling, side walls, floor
            draw.rectangle([x0, y0, x1 - 1, y1 - 1], fill=back_c)
            draw.polygon([(x0, y0), (x1, y0), (x1 - 30, y0 + 44), (x0 + 30, y0 + 44)], fill=ceil_c)
            draw.polygon([(x0, y0), (x0 + 30, y0 + 44), (x0 + 30, y1 - 66), (x0, y1)], fill=side_c)
            draw.polygon([(x1, y0), (x1 - 30, y0 + 44), (x1 - 30, y1 - 66), (x1, y1)], fill=side_c)
            draw.polygon([(x0 + 30, y1 - 66), (x1 - 30, y1 - 66), (x1, y1), (x0, y1)], fill=floor_c)
            # Subtle corner crease lines for interior box depth
            draw.line([(x0 + 30, y0 + 44), (x0 + 30, y1 - 66), (x1 - 30, y1 - 66), (x1 - 30, y0 + 44), (x0 + 30, y0 + 44)],
                      fill=(0, 0, 0, 36), width=2)

            # Ceiling lighting strips + soft glow halo
            for lx in (44, 144):
                draw.rectangle([x0 + lx - 10, y0 + 8, x0 + lx + 78, y0 + 34], fill=halo_c)
                draw.rectangle([x0 + lx, y0 + 14, x0 + lx + 68, y0 + 25], fill=lamp_c)

            # Room interior furniture silhouettes
            room_kind = idx % 4
            if room_kind in (0, 2):
                # Classroom: red motto header + green chalkboard + desk silhouettes
                draw.rectangle([x0 + 54, y0 + 68, x0 + 202, y0 + 82], fill=(154, 34, 32) if mode != 'dark' else (68, 30, 34))
                draw.rectangle([x0 + 48, y0 + 86, x0 + 208, y0 + 144], fill=(28, 62, 48) if mode != 'dark' else (24, 38, 36))
                # Subtle chalk marks
                if mode != 'dark':
                    draw.line([(x0 + 64, y0 + 104), (x0 + 142, y0 + 104)], fill=(214, 224, 210, 160), width=2)
                    draw.line([(x0 + 64, y0 + 118), (x0 + 178, y0 + 118)], fill=(214, 224, 210, 130), width=2)
                # Student desks & chairs
                desk_col = (146, 128, 104) if mode != 'dark' else (42, 44, 52)
                leg_col = (74, 72, 76) if mode != 'dark' else (24, 26, 32)
                for dx in (38, 92, 146, 192):
                    draw.rectangle([x0 + dx, y0 + 174, x0 + dx + 32, y0 + 186], fill=desk_col)
                    draw.rectangle([x0 + dx + 4, y0 + 186, x0 + dx + 28, y0 + 210], fill=leg_col)
            elif room_kind == 1:
                # Library / Study office: tall bookshelf with book spines + desk & warm lamp
                bx0 = x0 + 42
                draw.rectangle([bx0, y0 + 58, bx0 + 82, y0 + 184], fill=(92, 68, 48) if mode != 'dark' else (32, 30, 36))
                spine_cols = [(168, 56, 48), (48, 92, 146), (192, 152, 64), (58, 126, 84), (210, 204, 188)]
                for shelf in range(4):
                    sy = y0 + 64 + shelf * 28
                    draw.rectangle([bx0 + 4, sy, bx0 + 78, sy + 22], fill=(48, 38, 30) if mode != 'dark' else (22, 22, 28))
                    for bi in range(11):
                        sc = spine_cols[(shelf + bi) % len(spine_cols)]
                        if mode == 'dark':
                            sc = tuple(int(c * 0.35) for c in sc)
                        draw.rectangle([bx0 + 6 + bi * 6, sy + 3, bx0 + 11 + bi * 6, sy + 21], fill=sc)
                # Desk + lamp
                draw.rectangle([x0 + 140, y0 + 162, x0 + 216, y0 + 174], fill=(138, 114, 86) if mode != 'dark' else (38, 38, 46))
                draw.rectangle([x0 + 148, y0 + 174, x0 + 208, y0 + 208], fill=(64, 62, 66) if mode != 'dark' else (24, 24, 30))
                if mode == 'warm':
                    draw.ellipse([x0 + 158, y0 + 124, x0 + 196, y0 + 162], fill=(255, 226, 148, 120))
                    draw.polygon([(x0 + 168, y0 + 142), (x0 + 186, y0 + 142), (x0 + 190, y0 + 150), (x0 + 164, y0 + 150)], fill=(250, 232, 180))
            else:
                # Lab / Reading room: counter + cabinet + pendant lights
                draw.rectangle([x0 + 44, y0 + 152, x0 + 212, y0 + 166], fill=(166, 168, 166) if mode != 'dark' else (44, 48, 56))
                draw.rectangle([x0 + 50, y0 + 166, x0 + 206, y0 + 204], fill=(98, 106, 114) if mode != 'dark' else (30, 34, 42))
                for px_p in (88, 168):
                    draw.line([(x0 + px_p, y0 + 22), (x0 + px_p, y0 + 72)], fill=(48, 52, 58), width=2)
                    p_col = (255, 240, 198) if mode == 'warm' else ((236, 246, 255) if mode == 'cool' else (72, 76, 86))
                    draw.polygon([(x0 + px_p - 12, y0 + 72), (x0 + px_p + 12, y0 + 72), (x0 + px_p + 18, y0 + 84), (x0 + px_p - 18, y0 + 84)], fill=p_col)

            # Window treatments: half-drawn blinds or dual-side curtains
            treat = (idx + gx) % 3
            if treat == 0:
                # Half-drawn venetian blinds
                blind_h = rng.choice((84, 108, 128))
                slat_c = (218, 214, 204, 225) if mode != 'dark' else (72, 78, 90, 220)
                slat_sh = (96, 98, 104, 140)
                for sy in range(6, blind_h, 9):
                    draw.rectangle([x0 + 4, y0 + sy, x1 - 5, y0 + sy + 5], fill=slat_c)
                    draw.line([(x0 + 4, y0 + sy + 6), (x1 - 5, y0 + sy + 6)], fill=slat_sh, width=1)
            elif treat == 1:
                # Dual-side fabric curtains with vertical folds
                cur_c = (158, 168, 178, 232) if mode == 'cool' else ((176, 156, 134, 232) if mode == 'warm' else (48, 54, 68, 235))
                fold_c = (86, 92, 104, 140)
                cw = rng.choice((40, 48, 56))
                draw.rectangle([x0, y0, x0 + cw, y1 - 1], fill=cur_c)
                draw.rectangle([x1 - cw, y0, x1 - 1, y1 - 1], fill=cur_c)
                for fx in range(10, cw, 12):
                    draw.line([(x0 + fx, y0), (x0 + fx, y1 - 1)], fill=fold_c, width=2)
                    draw.line([(x1 - fx, y0), (x1 - fx, y1 - 1)], fill=fold_c, width=2)
            else:
                # Subtle diagonal glass sheen
                draw.polygon([(x0 + 18, y0), (x0 + 74, y0), (x0 + 148, y1), (x0 + 92, y1)], fill=(255, 255, 255, 22))

    # Apply smooth recessed window depth shadow & corner vignette per 256x256 cell
    arr = np.asarray(im, dtype=np.float32)
    yy, xx = np.mgrid[0:cell, 0:cell].astype(np.float32)
    u = xx / (cell - 1)
    v = yy / (cell - 1)
    top_sh = 0.46 + 0.54 * np.clip(v / 0.16, 0.0, 1.0)
    bot_sh = 0.68 + 0.32 * np.clip((1.0 - v) / 0.12, 0.0, 1.0)
    side_dist = np.minimum(u, 1.0 - u)
    side_sh = 0.60 + 0.40 * np.clip(side_dist / 0.11, 0.0, 1.0)
    rad = np.sqrt((u - 0.5) ** 2 + (v - 0.5) ** 2)
    corner_vig = np.clip(1.06 - 0.38 * (rad ** 1.6), 0.58, 1.0)
    cell_vig = (top_sh * bot_sh * side_sh * corner_vig)[..., None]
    vig_full = np.tile(cell_vig, (4, 4, 1))
    arr *= vig_full
    Image.fromarray(np.clip(arr, 0.0, 255.0).astype(np.uint8), 'RGB').save(path)


def save_tuckshop_sign_png(path):
    w, h = 1024, 220
    im = Image.new('RGBA', (w, h), (22, 108, 174, 255))
    draw = ImageDraw.Draw(im)
    draw.rectangle([8, 8, w - 9, h - 9], outline=(246, 204, 84, 255), width=6)
    draw.rectangle([18, 18, w - 19, 86], fill=(246, 204, 84, 255))
    draw.text((w / 2, 52), '蓝光校园小卖部 · 能量补给站', font=load_font(42), fill=(18, 52, 92, 255), anchor='mm')
    draw.text((w / 2, 150), '冰镇饮料 · 零食面包 · 热食便当  [按E补满体力]', font=load_font(32), fill=(250, 252, 255, 255), anchor='mm')
    im.save(path)


def save_bulletin_png(path):
    w, h = 768, 420
    im = Image.new('RGBA', (w, h), (242, 240, 234, 255))
    draw = ImageDraw.Draw(im)
    draw.rectangle([0, 0, w, 74], fill=(176, 30, 34, 255))
    draw.rectangle([10, 10, w - 11, h - 11], outline=(196, 152, 62, 255), width=5)
    draw.text((w / 2, 37), '富平蓝光中学 · 光荣榜与校园公告栏', font=load_font(32), fill=(252, 232, 168, 255), anchor='mm')
    cards = [
        (36, 98, 252, 390, (226, 238, 250, 255), '学风标兵榜', ['高三(1)班 全员达标', '抓实日清 精讲多练', '清华北大冲刺组']),
        (276, 98, 492, 390, (252, 240, 222, 255), '校园运动会', ['百米竞速赛开启', '三分球挑战火热中', '全校12地标巡礼']),
        (516, 98, 732, 390, (228, 244, 232, 255), '作息与安全', ['早读 07:10-07:50', '晚自习 19:00-21:50', '校内限速 40km/h']),
    ]
    f_h = load_font(22)
    f_b = load_font(16)
    for x0, y0, x1, y1, bg, title, lns in cards:
        draw.rectangle([x0, y0, x1, y1], fill=bg, outline=(168, 174, 184, 255), width=2)
        draw.text(((x0 + x1) / 2, y0 + 28), title, font=f_h, fill=(28, 48, 86, 255), anchor='mm')
        for idx, ln in enumerate(lns):
            draw.text(((x0 + x1) / 2, y0 + 82 + idx * 54), ln, font=f_b, fill=(44, 52, 64, 255), anchor='mm')
    im.save(path)


def save_vending_png(path):
    w, h = 256, 512
    im = Image.new('RGBA', (w, h), (22, 32, 48, 255))
    draw = ImageDraw.Draw(im)
    # Lit glass drink showcase upper half
    draw.rectangle([18, 22, w - 19, 310], fill=(214, 238, 252, 255), outline=(64, 148, 212, 255), width=4)
    can_cols = [(224, 42, 46), (34, 138, 218), (44, 182, 92), (242, 168, 28), (156, 78, 198)]
    for row in range(4):
        sy = 46 + row * 64
        draw.rectangle([22, sy + 44, w - 23, sy + 50], fill=(92, 108, 124, 255))
        for col in range(5):
            sx = 30 + col * 40
            c = can_cols[(row + col) % len(can_cols)]
            draw.rectangle([sx, sy + 6, sx + 26, sy + 42], fill=(*c, 255), outline=(255, 255, 255, 210), width=1)
    # Illuminated touchpad & pickup flap
    draw.rectangle([18, 330, 150, 366], fill=(42, 172, 224, 255))
    draw.text((84, 348), '冷热饮 ¥3-5', font=load_font(18), fill=(255, 255, 255, 255), anchor='mm')
    draw.rectangle([168, 330, 232, 374], fill=(40, 48, 60, 255), outline=(120, 180, 220, 255), width=2)
    draw.rectangle([28, 404, w - 29, 476], fill=(14, 18, 24, 255), outline=(88, 96, 112, 255), width=3)
    im.save(path)


def save_leaf_cluster_rgba(path):
    """512x512 lush botanical camphor/laurel leaf sprig with clean alpha mask."""
    import math
    import random
    from PIL import Image, ImageDraw, ImageFilter

    sz = 512
    img = Image.new('RGBA', (sz, sz), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    rng = random.Random(4207)

    draw.line([(256, 498), (252, 340), (260, 175), (255, 58)], fill=(72, 92, 46, 255), width=8)
    branches = [
        ((254, 410), (145, 325)),
        ((254, 395), (370, 315)),
        ((256, 300), (118, 200)),
        ((258, 290), (398, 195)),
        ((258, 195), (156, 108)),
        ((256, 190), (360, 104)),
    ]
    for p0, p1 in branches:
        draw.line([p0, p1], fill=(78, 104, 48, 255), width=5)

    def draw_leaf(cx, cy, angle_deg, length, width, base_col):
        ang = math.radians(angle_deg)
        ca, sa = math.cos(ang), math.sin(ang)
        pts = []
        steps = 22
        for i in range(steps):
            t = i / (steps - 1)
            lx = (t - 0.15) * length
            profile = math.sin(math.pi * (t ** 0.72)) * width * 0.5
            pts.append((cx + lx * ca - profile * sa, cy + lx * sa + profile * ca))
        for i in range(steps - 1, -1, -1):
            t = i / (steps - 1)
            lx = (t - 0.15) * length
            profile = -math.sin(math.pi * (t ** 0.72)) * width * 0.5
            pts.append((cx + lx * ca - profile * sa, cy + lx * sa + profile * ca))
        r, g, b = base_col
        draw.polygon(pts, fill=(r, g, b, 255))
        # Two halves catch different light along the central fold.
        draw.polygon(pts[:steps], fill=(int(.74*r), int(.80*g), int(.75*b), 255))
        for t in (.17, .32, .47, .62):
            for side in (-1, 1):
                x0, y0 = cx+length*t*ca, cy+length*t*sa
                off = side*width*.34*(1.0-t*.55)
                draw.line([(x0, y0), (x0+.13*length*ca-off*sa, y0+.13*length*sa+off*ca)],
                          fill=(r+9, g+9, b+4, 255))
        tip = (cx + 0.84 * length * ca, cy + 0.84 * length * sa)
        stem = (cx - 0.12 * length * ca, cy - 0.12 * length * sa)
        draw.line([stem, tip], fill=(min(255, r + 26), min(255, g + 30), min(255, b + 12), 255), width=2)

    palette = [
        (44, 96, 36),
        (56, 118, 42),
        (68, 134, 48),
        (86, 146, 52),
        (106, 152, 54),
        (48, 108, 40),
    ]
    leaf_specs = [
        (256, 420, -142, 138, 62), (256, 412, -38, 142, 64),
        (195, 365, -155, 136, 58), (320, 358, -25, 138, 60),
        (152, 322, -168, 128, 56), (366, 314, -12, 132, 58),
        (255, 320, -125, 144, 64), (258, 315, -55, 144, 64),
        (182, 248, -148, 142, 60), (332, 245, -32, 142, 60),
        (122, 198, -162, 132, 54), (394, 192, -18, 132, 54),
        (257, 232, -112, 140, 62), (258, 228, -68, 140, 62),
        (196, 150, -135, 134, 56), (318, 146, -45, 134, 56),
        (154, 108, -152, 118, 50), (362, 106, -28, 118, 50),
        (256, 124, -104, 128, 56), (256, 122, -76, 128, 56),
        (255, 76, -90, 120, 52),
    ]
    for idx, (cx, cy, ang, ln, wd) in enumerate(leaf_specs):
        col = palette[idx % len(palette)]
        jit_c = (
            max(20, min(220, col[0] + rng.randint(-10, 12))),
            max(40, min(230, col[1] + rng.randint(-12, 14))),
            max(15, min(140, col[2] + rng.randint(-6, 10))),
        )
        draw_leaf(cx + rng.randint(-6, 6), cy + rng.randint(-6, 6), ang + rng.uniform(-7, 7), ln, wd, jit_c)

    alpha = img.getchannel('A').filter(ImageFilter.GaussianBlur(radius=0.8))
    img.putalpha(alpha)
    img.save(path)


def save_classroom_wall_charts(path):
    """High-res class duty schedule & inspirational honor wall chart texture."""
    from PIL import Image, ImageDraw

    w, h = 1024, 512
    img = Image.new('RGB', (w, h), (238, 240, 236))
    draw = ImageDraw.Draw(img)
    f_hdr = load_font(34)
    f_sub = load_font(22)
    f_body = load_font(18)

    draw.rectangle([0, 0, w - 1, h - 1], outline=(112, 74, 42), width=14)
    draw.rectangle([28, 28, 496, h - 28], fill=(248, 249, 246), outline=(52, 92, 152), width=4)
    draw.rectangle([28, 28, 496, 86], fill=(32, 76, 142))
    draw.text((135, 38), '高一(1)班 课程与值日表', font=f_hdr, fill=(255, 255, 255))
    rows = [
        '第一节 08:00  语文   |  值日: 第一组',
        '第二节 08:55  数学   |  黑板: 李明',
        '第三节 10:00  英语   |  讲台: 陈悦',
        '第四节 10:55  物理   |  门窗: 张磊',
        '第五节 14:20  化学   |  地面: 第三组',
        '第六节 15:15  地理   |  班风: 勤学笃行',
    ]
    for i, line in enumerate(rows):
        y = 114 + i * 56
        draw.rectangle([48, y, 476, y + 44], fill=(235, 242, 250) if i % 2 == 0 else (248, 250, 252), outline=(196, 210, 226), width=1)
        draw.text((62, y + 10), line, font=f_body, fill=(28, 42, 64))

    draw.rectangle([528, 28, w - 28, h - 28], fill=(252, 247, 242), outline=(176, 46, 42), width=4)
    draw.rectangle([528, 28, w - 28, 86], fill=(176, 42, 38))
    draw.text((626, 38), '班级光荣榜 · 蓝光中学', font=f_hdr, fill=(255, 244, 210))
    honors = [
        '月度优秀学习小组：第三学习小组',
        '数学学科标兵：王同学 · 林同学',
        '英语口语之星：周同学 · 吴同学',
        '校园文明卫生流动红旗：高一(1)班',
        '每日目标：多读一页书，多解一道题',
    ]
    for i, line in enumerate(honors):
        y = 116 + i * 64
        draw.ellipse([552, y + 8, 574, y + 30], fill=(214, 158, 38))
        draw.text((590, y + 8), line, font=f_sub, fill=(64, 34, 28))

    img.save(path)


def save_podium_screen(path):
    """Smartboard / Teacher podium monitor crisp UI display texture."""
    from PIL import Image, ImageDraw

    w, h = 640, 384
    img = Image.new('RGB', (w, h), (18, 34, 58))
    draw = ImageDraw.Draw(img)
    f_hdr = load_font(26)
    f_txt = load_font(18)

    draw.rectangle([0, 0, w, 46], fill=(26, 62, 108))
    draw.text((18, 9), '蓝光中学智慧课堂 · 高中数学几何专题', font=f_hdr, fill=(235, 246, 255))
    draw.rectangle([18, 60, 428, 336], fill=(244, 248, 252), outline=(92, 146, 212), width=2)
    draw.text((34, 74), '空间立体几何：光线追踪与向量夹角', font=f_txt, fill=(20, 44, 82))
    draw.polygon([(120, 290), (260, 290), (210, 145)], outline=(24, 96, 178), width=3)
    draw.line([(210, 145), (345, 250), (260, 290)], fill=(198, 64, 48), width=3)
    draw.line([(120, 290), (345, 250)], fill=(48, 142, 86), width=2)
    draw.text((36, 304), 'cos(theta) = (n . L) / (|n| |L|)', font=f_txt, fill=(56, 72, 98))
    draw.rectangle([442, 60, 622, 336], fill=(24, 46, 78), outline=(70, 118, 178), width=2)
    for i, item in enumerate(['1. 课程讲义 PDF', '2. 3D几何演示', '3. 随堂测验 10题', '4. 投影已连接', '5. 教室照明 正常']):
        draw.rectangle([454, 76 + i * 48, 610, 112 + i * 48], fill=(38, 72, 118) if i == 1 else (30, 56, 92))
        draw.text((464, 83 + i * 48), item, font=f_txt, fill=(224, 238, 255))
    draw.rectangle([0, 348, w, h], fill=(12, 24, 42))
    draw.text((18, 355), 'HDMI-1   ·   教学一体机   ·   已连接', font=f_txt, fill=(148, 192, 236))
    img.save(path)


def save_classroom_rear_banner(path):
    """Photo 71: red lettering on a blue coastal banner above the back board."""
    import math

    w, h = 1400, 180
    img = Image.new('RGB', (w, h))
    draw = ImageDraw.Draw(img)
    for y in range(h):
        t = y / h
        color = (int(14 + 150*t), int(88 + 155*t), int(158 + 125*t)) if t < 0.73 else (14, 100, 145)
        draw.line((0, y, w, y), fill=color)
    for y in range(134, h, 6):
        draw.line([(x, y + 2*math.sin(x*0.08 + y)) for x in range(0, w, 4)], (56, 144, 174))
    draw.rectangle((2, 2, w-3, h-3), outline=(205, 223, 217), width=4)
    msg = '落实“背会、听懂、会做”    追求“学精、用熟、善成”'
    draw.text((w//2, h//2), msg, font=load_font(53), fill=(159, 39, 32),
              stroke_width=2, stroke_fill=(251, 241, 219), anchor='mm')
    img.save(path)


def save_classroom_daily_task_board(path):
    """Keep the v8 daily assignments alongside a chalk-drawn class bulletin."""
    w, h = 1024, 384
    img = Image.new('RGB', (w, h), (38, 62, 48))
    draw = ImageDraw.Draw(img)
    draw.rectangle((0, 0, w-1, h-1), outline=(138, 132, 109), width=9)
    cream, gold, pink, blue = (223, 227, 200), (211, 191, 114), (215, 149, 137), (143, 193, 193)
    draw.line((597, 14, 597, 370), fill=gold, width=2)
    draw.text((795, 54), '每日学习任务', font=load_font(36), fill=cream, anchor='mm')
    lines = ('语文：古诗文默写 + 文言实词梳理', '数学：立体几何空间向量练习 1-8',
             '英语：Unit 3 重点词汇与完形巩固', '物理：牛顿运动定律综合专题')
    body = load_font(21)
    for i, line in enumerate(lines):
        y = 90 + i*67
        draw.line((599, y, 1009, y), fill=(112, 138, 117), width=2)
        draw.text((617, y+31), line, font=body, fill=cream, anchor='lm')
    draw.text((312, 75), '习惯就是力量', font=load_font(46), fill=gold, anchor='mm')
    draw.text((307, 135), '收心 · 拓新', font=load_font(30), fill=cream, anchor='mm')
    for i, line in enumerate(('把目标写在纸上，把行动放在今天。', '安静阅读，专心听讲，勤于思考。', '每天进步一点，积小步而至千里。')):
        y = 192 + i*53
        draw.text((304, y), line, font=body, fill=(pink, blue, cream)[i], anchor='mm')
        draw.line((117, y+19, 493, y+19), fill=(100, 129, 102))
    for x, sign in ((75, 1), (526, -1)):
        draw.line((x, 345, x+sign*9, 234, x-sign*11, 127), fill=gold, width=3)
        for i in range(6):
            y = 315-i*31
            dx = sign*(1 if i % 2 else -1)
            draw.line([(x, y), (x+dx*31, y-30), (x+dx*15, y-6), (x, y)], fill=blue, width=3)
    img.save(path)


def save_classroom_workbook(path):
    """One spread shared by curved open books; keep a blank gutter for the fold."""
    img = Image.new('RGB', (512, 320), (236, 229, 208))
    draw = ImageDraw.Draw(img)
    ink, teal = (64, 67, 66), (50, 109, 123)
    heading, body = load_font(17), load_font(11)
    for x, title in ((16, '01   解析几何'), (272, '02   课堂练习')):
        draw.text((x, 14), title, fill=teal, font=heading)
        draw.line((x, 43, x+220, 43), teal, 2)
        for i, text in enumerate(('1. 求椭圆的长轴和短轴。', '2. 写出焦点坐标，标明离心率。', '3. 试用向量法求解。')):
            y = 55+i*82
            draw.text((x, y), text, fill=ink, font=body)
            for line in range(3):
                draw.line((x, y+26+line*14, x+(132 if i == 0 else 213), y+26+line*14), fill=(174, 177, 165))
        draw.ellipse((x+150, 76, x+213, 107), outline=teal, width=2)
        draw.line((x+142, 91, x+221, 91), ink)
        draw.line((x+181, 69, x+181, 115), ink)
    img.save(path)


def main():
    walk_zip = PAYLOAD / 'walk-assets-v2.1.0.zip'
    raw = {}
    tex_dir = TEX_WORK / 'tex'
    tex_dir.mkdir(parents=True, exist_ok=True)
    for png in tex_dir.glob('*.png'):
        raw[png.stem] = png
    with zipfile.ZipFile(walk_zip) as z:
        for info in z.infolist():
            dst = TEX_WORK / info.filename
            dst.parent.mkdir(parents=True, exist_ok=True)
            if info.filename.startswith('tex/') and info.filename.endswith('.webp'):
                png_path = dst.with_suffix('.png')
                if not png_path.is_file():
                    dst.write_bytes(z.read(info.filename))
                    Image.open(dst).save(png_path)
                    raw[dst.stem] = png_path
            else:
                dst.write_bytes(z.read(info.filename))
                if info.filename == 'sky.hdr.gz':
                    (TEX_WORK / 'sky.hdr').write_bytes(gzip.decompress(dst.read_bytes()))
                elif info.filename == 'tree-lod.json.gz':
                    (TEX_WORK / 'tree_lod.json').write_bytes(gzip.decompress(dst.read_bytes()))

    tinted = TEX_WORK / 'tinted'
    tinted.mkdir(exist_ok=True)
    # v6.0.0: Documentary photorealistic facade calibration (rich warm stone/plaster + real terracotta brick contrast, natural dark asphalt).
    _plaster_src = 'plaster_color' if 'plaster_color' in raw else 'brick_color'
    _brick_src = 'brick_color' if 'brick_color' in raw else _plaster_src
    tint_specs = [
        ('front_brick', _brick_src, (1.00, 0.74, 0.58), 0.78, 0.98),
        ('brick',   _brick_src,    (0.94, 0.78, 0.67), 0.84, 0.95),
        ('warm',    _plaster_src,  (0.93, 0.87, 0.78), 0.60, 0.94),
        ('peach',   _plaster_src,  (0.90, 0.78, 0.66), 0.64, 0.92),
        ('rust',    _brick_src,    (0.91, 0.66, 0.54), 0.86, 0.93),
        ('wine',    _brick_src,    (0.85, 0.60, 0.55), 0.82, 0.89),
        ('pink',    _plaster_src,  (0.92, 0.83, 0.79), 0.54, 0.94),
        ('rose',    _plaster_src,  (0.91, 0.77, 0.71), 0.64, 0.93),
        ('terrace', 'paving_color',  (0.75, 0.76, 0.78), 0.34, 0.84),
        ('pave',    'paving_color',  (0.64, 0.66, 0.70), 0.32, 0.82),
        ('roof',    'paving_color',  (0.65, 0.67, 0.68), 0.38, 0.88),
        ('slab',    'paving_color',  (0.64, 0.67, 0.68), 0.38, 0.90),
        ('road',    'asphalt_color', (0.81, 0.83, 0.86), 0.25, 1.05),
        ('soil',    'asphalt_color', (0.74, 0.69, 0.62), 0.50, 0.92),
        ('lawn',    'grass_color',   (0.64, 0.80, 0.50), 0.88, 0.94),
        ('green',   'grass_color',   (0.54, 0.74, 0.44), 0.90, 0.92),
        ('fern',    'grass_color',   (0.46, 0.68, 0.40), 0.90, 0.90),
        ('pitch',   'grass_color',   (0.50, 0.75, 0.45), 0.90, 0.93),
        ('stripe',  'grass_color',   (0.58, 0.82, 0.50), 0.90, 0.96),
    ]
    for name, src_key, rgb, sat, br in tint_specs:
        tint_image(raw[src_key], tinted / f'{name}.png', rgb, sat, br)

    if 'tree_leaves' in raw:
        tint_image(raw['tree_leaves'], raw['tree_leaves'], (0.90, 1.03, 0.84), sat=1.05, bright=1.02)

    signs = TEX_WORK / 'signs'
    signs.mkdir(exist_ok=True)
    save_text_png(signs / 'sign_main_motto.png', '为学生终身发展和幸福人生奠基', 1400, 150, font_size=84)
    save_text_png(signs / 'sign_main_west.png', '文化塑造思想', 960, 140, font_size=88)
    save_text_png(signs / 'sign_main_east.png', '教育改变命运', 960, 140, font_size=88)
    save_banner_png(signs / 'sign_main_led.png', '全面关爱学子成长 · 抓实日清提质量 · 名师示范展风采',
                    bg=(20, 10, 12, 255), fg=(255, 58, 44, 255), border=(56, 36, 38, 255), font_size=38)
    save_text_png(signs / 'sign_west_roof.png', '建国际学校', 1000, 180, font_size=116)
    save_text_png(signs / 'sign_east_roof.png', '创中国名校', 1000, 180, font_size=116)
    save_text_png(signs / 'sign_lg1.png', '蓝光第一', 640, 150, fill=(76, 146, 198, 255), stroke=(24, 58, 86, 255), font_size=102)
    save_text_png(signs / 'sign_wm1.png', '我们第一', 640, 150, fill=(76, 146, 198, 255), stroke=(24, 58, 86, 255), font_size=102)
    save_sanzijing_png(signs / 'sign_sanzijing.png')
    save_blue_board_png(signs / 'board_0.png', '中国梦战略思想', ['国家富强 · 民族振兴 · 人民幸福', '人民有信仰  国家有力量'])
    save_blue_board_png(signs / 'board_1.png', '社会主义核心价值观', ['富强 民主 文明 和谐 · 自由 平等 公正 法治', '爱国 敬业 诚信 友善'])
    save_blue_board_png(signs / 'board_2.png', '坚持党的教育方针', ['立德树人 · 全面发展 · 办人民满意教育', '成功是奋斗出来的'])
    save_blue_board_png(signs / 'board_3.png', '争做“四有”好老师', ['有理想信念 · 有道德情操 · 有扎实学识', '为学生终身发展奠基'])
    save_banner_png(signs / 'banner_avenue.png', '树文明新风   育时代新人   建文明校园')

    # v4.0.0 Douyin real-world visual additions
    save_gate_monument_png(signs / 'gate_monument.png')
    save_banner_png(signs / 'portico_ethos.png', '严谨   ·   求实   ·   勤奋   ·   创新',
                    bg=(28, 30, 36, 255), fg=(232, 192, 102, 255), border=(162, 130, 68, 255), w=1200, h=140, font_size=54)
    from campus_teaching import paint_signs
    paint_signs(signs, load_font)
    save_chalkboard_png(signs / 'classroom_chalkboard.png')
    save_banner_png(signs / 'classroom_slogan.png', '“懂、会做”    追求    “学精、用活、善成”',
                    bg=(184, 28, 26, 255), fg=(248, 224, 128, 255), border=(238, 198, 92, 255), w=1200, h=128, font_size=50)
    save_interior_atlas_png(signs / 'interior_room_atlas.png')
    save_tuckshop_sign_png(signs / 'sign_tuckshop.png')
    save_bulletin_png(signs / 'sign_bulletin.png')
    save_vending_png(signs / 'sign_vending.png')
    save_classroom_wall_charts(signs / 'classroom_wall_charts.png')
    save_classroom_rear_banner(signs / 'classroom_rear_banner.png')
    save_classroom_daily_task_board(signs / 'classroom_daily_task_board.png')
    save_classroom_workbook(signs / 'classroom_workbook.png')
    save_podium_screen(signs / 'podium_screen.png')

    tex_dir = TEX_WORK / 'tex'
    tex_dir.mkdir(exist_ok=True)
    from campus_landscape import generate_atlases
    save_leaf_cluster_rgba(tex_dir / 'leaf_cluster_rgba.png')
    generate_atlases(tex_dir)

    print('Prepared all v7.0 botanical, classroom, CC0 PBR textures and signage PNGs in:', TEX_WORK)


if __name__ == '__main__':
    main()
