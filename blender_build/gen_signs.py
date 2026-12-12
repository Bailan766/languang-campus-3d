"""Pre-generate documentary-calibrated PBR texture variants & crisp CJK campus signage PNGs.
Runs in standard Python 3 (with Pillow) before Blender 4.2 LTS headless build so every Blender
Principled BSDF material uses direct glTF-2.0-compliant Image Texture links!
"""
import gzip
import json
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


def main():
    walk_zip = PAYLOAD / 'walk-assets-v2.1.0.zip'
    raw = {}
    with zipfile.ZipFile(walk_zip) as z:
        for info in z.infolist():
            dst = TEX_WORK / info.filename
            dst.parent.mkdir(parents=True, exist_ok=True)
            dst.write_bytes(z.read(info.filename))
            if info.filename.startswith('tex/') and info.filename.endswith('.webp'):
                png_path = dst.with_suffix('.png')
                Image.open(dst).save(png_path)
                raw[dst.stem] = png_path
            elif info.filename == 'sky.hdr.gz':
                (TEX_WORK / 'sky.hdr').write_bytes(gzip.decompress(dst.read_bytes()))
            elif info.filename == 'tree-lod.json.gz':
                (TEX_WORK / 'tree_lod.json').write_bytes(gzip.decompress(dst.read_bytes()))

    # Pre-tint documentary-realistic PBR albedo PNGs (matching V1/V2/V3 & 82 real photos, zero plastic saturation!)
    tinted = TEX_WORK / 'tinted'
    tinted.mkdir(exist_ok=True)
    tint_specs = [
        ('brick',   'brick_color',   (0.88, 0.72, 0.64), 0.72, 1.15),
        ('warm',    'brick_color',   (0.95, 0.78, 0.67), 0.72, 1.18),
        ('peach',   'brick_color',   (0.98, 0.82, 0.70), 0.70, 1.22),
        ('rust',    'brick_color',   (0.84, 0.56, 0.48), 0.76, 1.10),
        ('wine',    'brick_color',   (0.76, 0.44, 0.42), 0.80, 1.05),
        ('pink',    'brick_color',   (0.94, 0.68, 0.70), 0.68, 1.15),
        ('rose',    'brick_color',   (0.84, 0.56, 0.60), 0.68, 1.12),
        # Weathered gray granite plaza (replaces artificial chessboard!)
        ('terrace', 'paving_color',  (0.94, 0.94, 0.92), 0.35, 1.18),
        ('pave',    'paving_color',  (0.86, 0.86, 0.85), 0.35, 1.12),
        ('roof',    'paving_color',  (0.74, 0.74, 0.72), 0.30, 1.04),
        ('slab',    'paving_color',  (0.72, 0.74, 0.72), 0.30, 1.05),
        ('road',    'asphalt_color', (0.86, 0.87, 0.86), 0.25, 1.12),
        ('soil',    'asphalt_color', (0.84, 0.83, 0.79), 0.35, 1.10),
        ('lawn',    'grass_color',   (0.74, 0.80, 0.66), 0.65, 1.05),
        ('green',   'grass_color',   (0.64, 0.72, 0.56), 0.68, 1.02),
        ('fern',    'grass_color',   (0.56, 0.66, 0.48), 0.70, 0.98),
        ('pitch',   'grass_color',   (0.58, 0.76, 0.58), 0.72, 1.06),
        ('stripe',  'grass_color',   (0.64, 0.82, 0.64), 0.72, 1.10),
    ]
    for name, src_key, rgb, sat, br in tint_specs:
        tint_image(raw[src_key], tinted / f'{name}.png', rgb, sat, br)

    # Enhance botanical foliage leaf texture slightly for lush natural campus canopy
    if 'tree_leaves' in raw:
        tint_image(raw['tree_leaves'], raw['tree_leaves'], (0.86, 1.04, 0.78), sat=1.12, bright=1.08)

    # Generate all real-photo signage PNGs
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

    print('Prepared all documentary PBR textures and signage PNGs in:', TEX_WORK)


if __name__ == '__main__':
    main()
