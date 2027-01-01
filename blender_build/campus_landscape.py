"""Batched planting and a non-playable residential horizon for the R2 campus.

Texture generation runs under the CI host Python, mesh assembly runs in Blender.
All distance units after registration are metres.
"""
import math
import random


def generate_atlases(folder):
    from PIL import Image, ImageDraw, ImageFilter
    rng = random.Random(8210)
    atlas = Image.new('RGBA', (1024, 1024), (58, 82, 42, 0))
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
                    rgb = ((66, 118, 48), (48, 96, 44), (78, 120, 52))[cell]
                    leaf(x, y, a, rng.uniform(42, 78), rng.uniform(11, 19),
                         shade(rgb, rng.uniform(.66, 1.24)*(.54+.62*t)))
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
        color = rng.choice(((74, 102, 44), (88, 114, 54), (138, 126, 68), (48, 82, 38)))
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

    # Keep the shader's 8x8 room grid. Broad paired windows, solid piers and
    # slab edges survive mipmapping; evening lights come from the shader.
    facade = Image.new('RGB', (1024, 1024))
    draw = ImageDraw.Draw(facade)
    for i in range(8):
        for j in range(8):
            def box(a, b, c, d, rgb):
                draw.rectangle((i*128+a, j*128+b, i*128+c, j*128+d), fill=rgb)

            # Bays 0–1 form the recessed gallery in the nearer rows. The
            # asymmetric pier widths also join bays 6–7 into a longer ribbon.
            left, right = ((8, 2), (2, 8), (21, 21), (21, 21),
                           (36, 36), (19, 19), (14, 3), (3, 14))[i]
            wall = (173, 165, 154) if i != 4 else (157, 151, 144)
            wall = shade(wall, rng.uniform(.97, 1.03))
            box(0, 0, 127, 127, wall)
            box(0, 0, 127, 5, shade(wall, 1.12))
            box(0, 6, 127, 10, shade(wall, .79))
            x0, x1 = left, 127-right
            sill = 100 if i < 2 else 87
            box(x0, 18, x1, sill, (65, 66, 68))
            box(x0+3, 25, x1-3, sill-3, (159, 161, 158))
            panes = 3 if i in (0, 1, 6, 7) else 2
            for k in range(panes):
                u = x0 + 4 + (x1-x0-4)*k//panes
                v = x0 + (x1-x0-4)*(k+1)//panes
                glass = shade((75, 91, 107), rng.uniform(.84, 1.16))
                box(u, 27, v, sill-5, glass)
                if rng.random() < .32:
                    box(u, 27, v, rng.randint(42, sill-9), (140, 142, 139))
            box(x0, sill+1, x1, sill+5, shade(wall, 1.14))
            box(x0, sill+6, x1, sill+10, shade(wall, .72))
    facade.save(folder/'residential.png')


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


def _district_building(walls, caps, point, bays, depth, floors, row, finishes):
    """One existing plot, local +Y away from campus. No stacked wall skins."""
    (tint, phase), (roof_tint, shape), (core_tint, detail) = finishes
    bay, storey, base = 3.6, 3.07, -1.0
    width = bay*bays
    # Reduce the foot-to-eaves contrast with distance, leaving actual haze
    # and time-of-day colour to Godot. No sky colour baked into the walls.
    foot = (.59, .71, .82)[row]

    def shade(rgb, gain):
        return tuple(c*gain for c in rgb)

    def solid(points, color):
        caps.quad([point(*p) for p in points], (0, 0, 1, 1), color, color)

    def strip(p, q, z0, z1, color):
        solid(((*p, z0), (*q, z0), (*q, z1), (*p, z1)), color)

    def panel(p, q, levels, count, start, gain=1.):
        z = base + levels*storey
        color = shade(tint, gain)
        walls.quad((point(*p, base), point(*q, base), point(*q, z), point(*p, z)),
                   (start/8, 0, (start+count)/8, levels/8), shade(color, foot), color)

    # A shallow hipped roof on some lower blocks, otherwise a set-back end
    # wing or a single slab. Only the nearer rows need a deep gallery reveal.
    hip = floors <= 7 and shape[0] == 0
    split = not hip and (row == 0 or shape[1] != 0)
    wing = min(bays//2, 2 + shape[2]//2) if split else 0
    left_wing = shape[3] < 2
    setback = 1.25 + .38*detail[0]
    drop = min(floors-2, 1 + detail[1]//2)
    fascia = (.52, .40, 0.)[row]
    main_l, main_r = (wing, bays) if left_wing else (0, bays-wing)
    sections = [(main_l, main_r, 0., floors)]
    if split:
        lo, hi = (0, wing) if left_wing else (bays-wing, bays)
        sections.append((lo, hi, setback, floors-drop))

    top = base + floors*storey + fascia
    for lo, hi, front, levels in sections:
        x0, x1 = lo*bay, hi*bay
        z = base + levels*storey
        deck = z + fascia
        a, b, c, d = (x0, front), (x1, front), (x1, depth), (x0, depth)
        if front == 0 and hi-lo >= 4 and row < 2:
            # Replace two bays, not an overlay. The soffit faces downwards.
            n = (hi-lo-2)//2
            u, v = x0+n*bay, x0+(n+2)*bay
            recess = 1.05 if row == 0 else .82
            panel(a, (u, 0), levels, n, -n)
            panel((u, recess), (v, recess), levels, 2, 0, .79)
            panel((v, 0), b, levels, hi-lo-n-2, 2)
            reveal = shade(tint, .54)
            strip((u, 0), (u, recess), base, z, reveal)
            strip((v, recess), (v, 0), base, z, reveal)
            solid(((u, 0, z), (u, recess, z), (v, recess, z), (v, 0, z)), reveal)
        else:
            panel(a, b, levels, hi-lo, phase[0]+lo)
        panel(c, d, levels, hi-lo, phase[2]+bays-hi)
        edges = [(a, b), (c, d)]
        if hi == bays:
            panel(b, c, levels, round((depth-front)/bay), phase[1])
            edges.append((b, c))
        if lo == 0:
            panel(d, a, levels, round((depth-front)/bay), phase[3])
            edges.append((d, a))
        if fascia:
            for p, q in edges:
                strip(p, q, z, deck, roof_tint)
        perimeter = [(x, y, deck) for x, y in (a, b, c, d)]
        if hip:
            # Narrow flat ridge keeps the four pitches planar and all-quad.
            inset = depth*.36
            ridge = [(x, y, deck+depth*.15) for x, y in
                     ((inset, depth*.46), (width-inset, depth*.46),
                      (width-inset, depth*.54), (inset, depth*.54))]
            tile = (.63, .39, .34) if detail[2] < 2 else (.44, .48, .54)
            for i in range(4):
                solid((perimeter[i-1], perimeter[i], ridge[i], ridge[i-1]), tile)
            solid(ridge, tile)
        else:
            solid(perimeter, shade(roof_tint, .64))

    if split:
        # Only the exposed L of the party wall: front return and upper step.
        x = (main_l if left_wing else main_r)*bay
        p, q, r = (x, 0), (x, setback), (x, depth)
        if left_wing:
            strip(q, p, base, top, shade(tint, .68))
            strip(r, q, top-drop*storey, top, tint)
        else:
            strip(p, q, base, top, shade(tint, .68))
            strip(q, r, top-drop*storey, top, tint)

    if not hip and (row < 2 or not split):
        # One offset stair head instead of a repeated pair of roof boxes.
        u = (main_l + (main_r-main_l)*(.35 if detail[2] < 2 else .65))*bay
        v = depth*.57
        w = min(3.4, (main_r-main_l)*bay*.23)
        head = [(u-w, v-2.2), (u+w, v-2.2), (u+w, v+2.2), (u-w, v+2.2)]
        crown = top + 1.9 + .28*detail[3]
        for p, q in zip(head, head[1:]+head[:1]):
            strip(p, q, top, crown, core_tint)
        solid([(*p, crown) for p in head], shade(core_tint, .65))


def _district(collection, wall, roof):
    # R2 X is illustrative, not a surveyed set of blocks. Preserve the exact
    # e990063 lot sequence (including the three original finish/UV draws).
    rng = random.Random(8256)
    palette = ((.98, .94, .89), (.80, .88, 1.), (.97, .83, .74), (.88, .91, .94))

    def finish():
        gain = rng.uniform(.68, .98)
        color = tuple(gain*c for c in rng.choice(palette))
        return color, tuple(rng.randrange(4) for _ in range(4))

    # North, west, south, east. Keep the denser northern backdrop and the
    # lower southern view; leave gaps in the skyline for the mountain ridges.
    ranges = (((5, 7), (7, 12), (12, 19)),
              ((3, 6), (5, 9), (6, 12)),
              ((3, 5), (4, 7), (5, 9)),
              ((5, 7), (7, 11), (13, 20)))
    for side, offset in enumerate((327, 390, 362, 397)):
        blocks, caps = _Surface(), _Surface()
        ca, sa = round(math.cos(side*math.pi/2)), round(math.sin(side*math.pi/2))
        for row in range(3):
            edge = -offset-row*79+20
            while edge < offset+row*79-22:
                bays = rng.randint(6, 14) if row == 0 else rng.randint(5, 11)
                # Remap the old height distribution without moving the next lot.
                if row == 0:
                    rank = (rng.randint(4, 10)-4)/6
                elif row == 1:
                    rank = (rng.randint(9, 24)-9)/15
                else:
                    old = rng.randint(14, 34) if rng.random() > .25 else rng.randint(32, 44)
                    rank = (old-14)/30
                low, high = ranges[side][row]
                floors = low + round(rank*(high-low))
                depth = rng.uniform(13, 21)
                front = offset+row*79+rng.uniform(-14, 14)-depth/2

                def point(x, y, z, edge=edge, front=front, ca=ca, sa=sa):
                    # Existing setbacks are already Blender metres, +Z up.
                    u, v = edge+x, front+y
                    return (u*ca-v*sa, v*ca+u*sa, z)

                _district_building(blocks, caps, point, bays, depth, floors, row,
                                   (finish(), finish(), finish()))
                edge += bays*3.6+rng.uniform(12, 38)
        blocks.link('District_Walls_%d' % side, collection, wall)
        caps.link('District_Roofs_%d' % side, collection, roof)


def _distant_mountains(collection, mountain_mat):
    """Add a 360-degree 3-tier layered distant mountain horizon ring (Ref #2 & #4 atmospheric depth)."""
    ridges = _Surface()
    segs = 96
    for radius, base_h, peak_h, phase, col_low, col_mid, col_high in (
        (890.0, 18.0, 62.0, 0.4, (0.24, 0.34, 0.48), (0.32, 0.43, 0.58), (0.44, 0.56, 0.72)),
        (1240.0, 38.0, 128.0, 1.9, (0.32, 0.43, 0.60), (0.46, 0.58, 0.75), (0.66, 0.76, 0.90)),
        (1660.0, 62.0, 205.0, 3.3, (0.42, 0.54, 0.72), (0.62, 0.72, 0.88), (0.82, 0.88, 0.98)),
    ):
        pts_bot, pts_mid, pts_top = [], [], []
        for i in range(segs):
            a = i * math.tau / segs
            # Dramatic multi-harmonic mountain peaks (stronger alpine ridge to the north/east)
            ridge = (
                0.42 * math.sin(a * 3.0 + phase) +
                0.28 * math.sin(a * 7.0 - phase * 1.4) +
                0.18 * math.sin(a * 13.0 + phase * 2.1) +
                0.12 * math.cos(a * 21.0 - phase * 0.7)
            )
            ridge = max(0.0, ridge * 0.5 + 0.5) ** 1.32
            north_boost = 0.72 + 0.55 * max(0.0, math.sin(a + 0.5))
            h = base_h + peak_h * ridge * north_boost
            ca, sa = math.cos(a), math.sin(a)
            pts_bot.append((ca * radius, sa * radius, -6.0))
            pts_mid.append((ca * radius, sa * radius, h * 0.52))
            pts_top.append((ca * radius, sa * radius, h))
        for i in range(segs):
            ni = (i + 1) % segs
            ridges.quad((pts_bot[i], pts_bot[ni], pts_mid[ni], pts_mid[i]),
                        (0.0, 0.0, 1.0, 0.52), col_low, col_mid)
            ridges.quad((pts_mid[i], pts_mid[ni], pts_top[ni], pts_top[i]),
                        (0.0, 0.52, 1.0, 1.0), col_mid, col_high)
    ridges.link('District_Mountains', collection, mountain_mat)


def add_landscape(collection, convert, folder, load_img, make_mat):
    from campus_foliage import _material
    planting = _material('Mat_Botanical', (.1,.2,.05), load_img(folder/'botanical.png'), leaves=True)
    wall = _material('Mat_Residential', (.42,.39,.34), load_img(folder/'residential.png'))
    roof = make_mat('Mat_ResidentialRoof', (.34, .325, .30), .85)
    mountain = make_mat('Mat_Mountain', (.72, .80, .92), .92, double_sided=True)
    _planting(collection, convert, planting)
    _district(collection, wall, roof)
    _distant_mountains(collection, mountain)
