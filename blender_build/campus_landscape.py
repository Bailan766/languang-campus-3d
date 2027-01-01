"""Batched planting and a non-playable residential horizon for the R2 campus.

Texture generation runs under the CI host Python, mesh assembly runs in Blender.
All distance units after registration are metres.
"""
import math
import random


def generate_atlases(folder):
    from PIL import Image, ImageDraw, ImageFilter
    import numpy as np
    rng = random.Random(8210)
    atlas = Image.new('RGBA', (1024, 1024), (71, 94, 44, 0))
    draw = ImageDraw.Draw(atlas)

    def shade(rgb, t):
        return tuple(max(0, min(255, round(c*t))) for c in rgb)

    def leaf(x, y, angle, length, width, rgb):
        dx, dy = math.cos(angle), math.sin(angle)

        def pos(t, r):
            return (x+dx*t*length-dy*r*width, y+dy*t*length+dx*r*width)

        for side, light in ((-1, .81), (1, 1.09)):
            arc = [pos(i/10, side*math.sin(math.pi*i/10)**.84) for i in range(11)]
            draw.polygon(arc, fill=shade(rgb, light))
            for i in (.2, .36, .53, .67):
                draw.line([pos(i, 0), pos(i+.2, side*.65)], fill=shade(rgb, light+.07))
        draw.line([pos(0, 0), pos(.9, 0)], fill=shade(rgb, 1.25), width=2)

    # Three variations of woody sprigs, with the last one in bloom.
    for cell in range(3):
        ox, oy = (cell % 2)*512, (cell // 2)*512
        for branch in (-2, 2, -1, 1, 0):
            bx, by = ox+256+rng.uniform(-26, 26), oy+492
            ex, ey = ox+256+branch*78, oy+100+abs(branch)*55+rng.randint(-20, 25)
            draw.line([(bx, by), (ex, ey)], fill=(83, 74, 44), width=5)
            for i in range(9):
                t = .20 + i*.098
                x, y = bx+(ex-bx)*t, by+(ey-by)*t
                for side in (-1, 1):
                    a = -math.pi/2 + side*rng.uniform(.54, 1.45)+branch*.13
                    rgb = ((92, 148, 46), (58, 118, 48), (104, 146, 54))[cell]
                    leaf(x, y, a, rng.uniform(42, 78), rng.uniform(11, 19),
                         shade(rgb, rng.uniform(.66, 1.28)*(.54+.62*t)))
            if cell == 2:
                for _ in range(20):
                    x, y = ex+rng.uniform(-42, 42), ey+rng.uniform(-34, 30)
                    for j in range(5):
                        px, py = x+9*math.sin(j*math.tau/5), y+9*math.cos(j*math.tau/5)
                        draw.ellipse((px-7, py-7, px+7, py+7), fill=shade((248, 244, 236), rng.uniform(.86, 1.04)))
                    draw.ellipse((x-3, y-3, x+3, y+3), fill=(228, 178, 86))

    for _ in range(92):
        x = rng.uniform(645, 891)
        lean, h = rng.uniform(-121, 121), rng.uniform(172, 469)
        pts = [(x+lean*(i/8)**1.6, 1013-h*i/8) for i in range(9)]
        color = rng.choice(((94, 119, 44), (112, 135, 57), (163, 147, 78), (58, 94, 42)))
        for i in range(8):
            draw.line(pts[i:i+2], fill=shade(color, .45+i*.094), width=10-i)
    atlas.filter(ImageFilter.GaussianBlur(.48)).save(folder/'botanical.png')

    # Four canopy tiles, including the original leaf scan proxy. Fine ivory
    # racemes hang below the twigs of selected trees during the green season.
    crown = atlas.copy()
    crown.paste(Image.open(folder/'leaf_cluster_rgba.png'), (512,512))
    draw = ImageDraw.Draw(crown)
    for center in (95, 202, 310, 418):
        start = 512 + rng.randint(150,260)
        length = rng.randint(106,210)
        draw.line((center,start,center-8,start+length),fill=(126,111,65),width=4)
        for k in range(45):
            t = rng.random()
            x = center-8*t+rng.uniform(-37,37)*(1.05-t*.67)
            y = start+t*length
            r = rng.uniform(5,13)*(1.14-t*.5)
            draw.ellipse((x-r,y-r,x+r,y+r),fill=shade((226,223,190),rng.uniform(.58,.92)))
            draw.ellipse((x-r*.8,y-r*.8,x+.66*r,y+.15*r),fill=shade((250,249,234),rng.uniform(.84,1.0)))
    crown.filter(ImageFilter.GaussianBlur(.58)).save(folder/'canopy.png')

    # A repeat spans eight 3.6 m bays and eight floors. Alternate laid-back
    # balconies with double windows, curtains, sunshades and condenser units.
    facade = Image.new('RGB', (1024, 1024))
    draw = ImageDraw.Draw(facade)
    for i in range(8):
        for j in range(8):
            def box(a, b, c, d, rgb):
                draw.rectangle((i*128+a, j*128+b, i*128+c, j*128+d), fill=rgb)

            wall = shade((177, 160, 145) if i%4 != 2 else (130, 111, 99), rng.uniform(.94, 1.03))
            box(0, 0, 127, 127, wall)
            box(0, 0, 127, 4, shade(wall, .76))
            box(1, 0, 3, 127, shade(wall, .81))
            balcony = i in (0, 3, 4, 7)
            a = 6 if balcony else 24
            end = 111 if balcony else 86
            box(a-4, 16, 131-a, end+3, (79, 72, 66))
            box(a, 19, 127-a, end, (155, 154, 143))
            count = 4 if balcony else 3
            for n in range(count):
                u = a+3+int(n*(128-2*a)/count)
                v = a-3+int((n+1)*(128-2*a)/count)
                glass = shade((59, 73, 87), rng.uniform(.52, 1.50))
                box(u, 21, v, end-2, glass)
                if rng.random() < .42:
                    box(u, 21, v, rng.randint(36, end-4), shade((144, 142, 131), rng.uniform(.72, 1.12)))
            box(a, 38, 127-a, 40, (154, 156, 153))
            box(a, 19, 127-a, 23, (54, 54, 54))
            if balcony:
                box(3, 86, 125, 90, (53, 52, 48))
                for k in range(5, 126, 9):
                    box(k, 90, k+1, 112, (54, 54, 52))
                box(0, 113, 127, 124, shade(wall, 1.19))
                box(0, 125, 127, 127, shade(wall, .5))
            elif rng.random() < .7:
                box(60, 95, 105, 119, (79, 74, 69))
                box(65, 95, 107, 115, (174, 175, 165))
                box(69, 98, 88, 112, (98, 101, 98))
    data = np.asarray(facade).astype(np.float32)
    data += np.random.default_rng(82).normal(0, 3.2, (1024, 1024, 1))
    Image.fromarray(data.clip(0, 255).astype('uint8')).save(folder/'residential.png')


class _Surface:
    def __init__(self):
        self.xyz, self.faces, self.uv, self.tint = [], [], [], []

    def quad(self, points, rect, lower, upper):
        start = len(self.xyz)
        self.xyz.extend(points)
        self.faces.append((start, start+1, start+2, start+3))
        a, b, c, d = rect
        self.uv.extend(((a, b), (c, b), (c, d), (a, d)))
        self.tint.extend((lower, lower, upper, upper))

    def link(self, name, collection, material):
        import bpy
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.xyz, [], self.faces)
        mesh.materials.append(material)
        uv = mesh.uv_layers.new(name='UVMap')
        uv.data.foreach_set('uv', [c for point in self.uv for c in point])
        col = mesh.color_attributes.new(name='Col', type='BYTE_COLOR', domain='POINT')
        col.data.foreach_set('color', [c for rgb in self.tint for c in (*rgb, 1.)])
        mesh.color_attributes.active_color = col
        mesh.update()
        obj = bpy.data.objects.new(name, mesh)
        obj['preserve_uv'] = True
        collection.objects.link(obj)
        print(name, len(self.faces), 'quads')


def _planting(collection, convert, material):
    rng = random.Random(1282)
    tiles = [(.003, .503, .497, .997), (.503, .503, .997, .997),
             (.003, .003, .497, .497), (.503, .003, .997, .497)]
    foliage = _Surface()

    def sprig(x, y, z, a, w, h, lean, tile):
        dx, dy = math.cos(a), math.sin(a)
        sx, sy = -dy*w*.5, dx*w*.5
        tx, ty = x+dx*lean, y+dy*lean
        gain = rng.uniform(.72, 1.)
        foliage.quad(((x-sx, y-sy, z), (x+sx, y+sy, z),
                      (tx+sx, ty+sy, z+h), (tx-sx, ty-sy, z+h)),
                     tiles[tile], (.22, .28, .22), (gain, gain, gain*.92))

    def shrub(x, y, z, r, height, density, bloom=False, grass=True):
        spin = rng.random()*math.tau
        for i in range(density):
            a = spin+i*2.39996
            t = math.sqrt((i+.5)/density)
            dx, dy = math.cos(a), math.sin(a)
            top = height*(1-.49*t**3)*rng.uniform(.79, 1.10)
            base = max(0., top-.60) if i%3 else 0
            sprig(x+dx*r*t*.79, y+dy*r*t*.79, z+base, a+rng.uniform(-.89, .89),
                  rng.uniform(.43, .76), top-base, t*rng.uniform(.16, .43),
                  2 if bloom and i%8 == 0 else rng.randrange(2))
        if not grass:
            return
        for i in range(density//3):
            a = rng.uniform(0, math.tau)
            sprig(x+r*math.cos(a), y+r*math.sin(a), z, a, .36, rng.uniform(.14, .39), .07, 3)

    x, y, z = convert(1517, .16, 1106)
    for i in range(42):
        a = i*math.tau/42
        shrub(x+4.79*math.cos(a), y+4.79*math.sin(a), z-.11, .65, rng.uniform(.91, 1.14), 48, True, False)
        shrub(x+4.02*math.cos(a), y+4.02*math.sin(a), z+.50, .66, rng.uniform(.31,.46), 16, False, False)
    for i in range(46):
        a, r = i*2.39996, 3.7*math.sqrt(i/46)
        shrub(x+r*math.cos(a), y+r*math.sin(a), z+.53, .62, rng.uniform(.18,.32), 15, False, False)
    foliage.link('Campus_GardenBorders', collection, material)
    foliage = _Surface()
    for px in [662, 676, 691, 706, 721, 842, 857, 872, 887, 901]:
        shrub(*convert(px, .112, 676), 1.17, rng.uniform(1.40, 1.85), 128, True)
    foliage.link('Campus_GardenPlaza', collection, material)
    for pz in (1065, 1147):
        for start, end in ((849, 952), (987, 1116), (1197, 1293), (1315, 1436)):
            foliage = _Surface()
            for px in range(start, end, 5):
                x, y, z = convert(px, .034, pz)
                shrub(x, y+rng.uniform(-.13, .13), z, .86, rng.uniform(.72, 1.21), 40, px%3 == 0)
                for _ in range(11):
                    sprig(x+rng.uniform(-.8, .8), y+rng.choice((-1, 1))*rng.uniform(.8, 1.32),
                          z, rng.uniform(0, math.tau), .46, rng.uniform(.21, .53), .10, 3)
            foliage.link(f'Campus_Garden_{pz}_{start}', collection, material)


def _district(collection, wall, roof):
    # Setbacks are outside the playable and fly-camera bounds. The dense north
    # side follows the aerial reference, other elevations are illustrative.
    rng = random.Random(8256)
    for side, offset in enumerate((327, 390, 362, 397)):
        blocks, caps = _Surface(), _Surface()
        ca, sa = round(math.cos(side*math.pi/2)), round(math.sin(side*math.pi/2))

        def building(cx, cy, bays, floors, depth, base=-1, mechanical=False):
            height, width = (3.07*floors, 3.6*bays)
            dark = rng.uniform(.57, .95)
            tint = tuple(dark*c for c in rng.choice(((.99,.97,.96), (.85,.92,1.), (.98,.84,.77))))
            points = []
            for x, y in ((-1,-1), (1,-1), (1,1), (-1,1)):
                u, v = cx+x*width/2, cy+y*depth/2
                points.append((u*ca-v*sa, v*ca+u*sa))
            for j, p in enumerate(points):
                q = points[(j+1)%4]
                n = bays if j%2 == 0 else round(depth/3.6)
                u = rng.randrange(4)*.25
                surface = caps if mechanical else blocks
                surface.quad(((*p,base), (*q,base), (*q,base+height), (*p,base+height)),
                             (u, 0, u+n/8, floors/8), tuple(c*.62 for c in tint), tint)
            caps.quad([(*p, base+height) for p in points], (0,0,1,1), tint, tint)
            if not mechanical:
                building(cx+width*.15, cy, 2, 1, 5.6, base+height, True)
                building(cx-width*.25, cy, 1, .64, 4.2, base+height, True)

        for row in range(3):
            edge = -offset-row*79+20
            while edge < offset+row*79-22:
                bays = rng.randint(6, 14) if row == 0 else rng.randint(5, 11)
                if row == 0:
                    floors = rng.randint(4, 10)
                elif row == 1:
                    floors = rng.randint(9, 24)
                else:
                    floors = rng.randint(14, 34) if rng.random() > 0.25 else rng.randint(32, 44)
                if side == 2:
                    floors = max(4, int(floors*.57))
                depth = rng.uniform(13, 21)
                building(edge+bays*1.8, offset+row*79+rng.uniform(-14, 14), bays, floors, depth)
                edge += bays*3.6+rng.uniform(12, 38)
        blocks.link('District_Walls_%d' % side, collection, wall)
        caps.link('District_Roofs_%d' % side, collection, roof)


def _distant_mountains(collection, mountain_mat):
    """Add a 360-degree layered distant mountain horizon ring (Ref #2 & #4 atmospheric depth)."""
    ridges = _Surface()
    segs = 96
    for layer, (radius, base_h, peak_h, phase, col_low, col_high) in enumerate((
        (980.0, 26.0, 86.0, 0.4, (0.28, 0.38, 0.54), (0.44, 0.56, 0.72)),
        (1340.0, 52.0, 178.0, 1.9, (0.36, 0.48, 0.68), (0.76, 0.84, 0.96)),
    )):
        pts_bot, pts_top = [], []
        for i in range(segs):
            a = i * math.tau / segs
            # Dramatic multi-harmonic mountain peaks (stronger alpine ridge to the north/east)
            ridge = (
                0.42 * math.sin(a * 3.0 + phase) +
                0.28 * math.sin(a * 7.0 - phase * 1.4) +
                0.18 * math.sin(a * 13.0 + phase * 2.1) +
                0.12 * math.cos(a * 21.0 - phase * 0.7)
            )
            ridge = max(0.0, ridge * 0.5 + 0.5) ** 1.35
            north_boost = 0.72 + 0.55 * max(0.0, math.sin(a + 0.5))
            h = base_h + peak_h * ridge * north_boost
            ca, sa = math.cos(a), math.sin(a)
            pts_bot.append((ca * radius, sa * radius, -6.0))
            pts_top.append((ca * radius, sa * radius, h))
        for i in range(segs):
            ni = (i + 1) % segs
            ridges.quad((pts_bot[i], pts_bot[ni], pts_top[ni], pts_top[i]),
                        (0.0, 0.0, 1.0, 1.0), col_low, col_high)
    ridges.link('District_Mountains', collection, mountain_mat)


def add_landscape(collection, convert, folder, load_img, make_mat):
    from campus_foliage import _material
    planting = _material('Mat_Botanical', (.1,.2,.05), load_img(folder/'botanical.png'), leaves=True)
    wall = _material('Mat_Residential', (.42,.39,.34), load_img(folder/'residential.png'))
    roof = make_mat('Mat_ResidentialRoof', (.21,.195,.17), .85)
    mountain = make_mat('Mat_Mountain', (.72, .80, .92), .92, double_sided=True)
    _planting(collection, convert, planting)
    _district(collection, wall, roof)
    _distant_mountains(collection, mountain)
