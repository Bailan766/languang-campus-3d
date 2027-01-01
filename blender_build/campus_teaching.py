"""Registered teaching blocks. The schedule and numbering are illustrative.

The same JSON drives baked mesh placement, door pivots, walking and wayfinding.
"""
import json
import math
from pathlib import Path

PLAN = json.loads((Path(__file__).resolve().parents[1] / 'godot-campus/data/teaching.json').read_text(encoding='utf8'))
LESSONS = [
    ('数学', '直线的斜率', ['斜率 k = (y₂ − y₁) / (x₂ − x₁)', '点斜式    y − y₀ = k (x − x₀)', '例题    A (1, 2)    B (3, 6)', '求经过 A 和 B 的直线方程。']),
    ('语文', '古诗中的意象', ['山色  ·  暮霭  ·  归鸟', '从远景读到近景', '圈出写景的词语，体会动静。', '练笔    用三句话写黄昏的校园。']),
    ('物理', '匀变速直线运动', ['速度    v = v₀ + at', '位移    x = v₀t + at² / 2', '图像的斜率表示加速度。', '练习    比较图中两段运动。']),
    ('英语', 'A day at school', ['We walked past the library.', 'The light fell across the desks.', 'What did you notice on your way?', 'Write a short diary entry.']),
    ('地理', '等高线地形图', ['等高距    相邻两条线的高度差', '线密坡陡，线疏坡缓。', '观察山脊与山谷的形态。', '读图    选择较平缓的登山路线。']),
    ('化学', '物质的量', ['物质的量    n = m / M', '质量的单位    g', '摩尔质量的单位    g / mol', '练习    18 g 水的物质的量是多少？']),
    ('历史', '丝绸之路', ['长安    河西走廊    西域', '观察交通路线和地形的关系。', '列举往来的物产与文化。', '讨论    商路怎样改变沿途的城市？']),
    ('美术', '一点透视', ['视平线    消失点    辅助线', '先画出教室的后墙。', '向消失点连接四个墙角。', '加入窗框和桌椅，检查近大远小。']),
]


def lesson_index(number):
    return (number%100-1 + (number//100-1)*3) % len(LESSONS)


def paint_signs(folder, font):
    from PIL import Image, ImageDraw
    # Existing campus wording on the narrow vermilion pillar panels.
    for i, line in enumerate(('严谨求实勤奋创新', '文化塑造思想教育改变命运')):
        panel = Image.new('RGB', (128, 1536), (182, 40, 26))
        brush = ImageDraw.Draw(panel)
        gold = (255, 216, 118)
        brush.rectangle((5, 6, 122, 1529), outline=(245, 173, 74), width=3)
        for j, ch in enumerate(line):
            brush.text((64, 60+(j+.5)*1416/len(line)), ch, font=font(86), fill=gold, anchor='mm')
        panel.save(folder / f'pillar_{i}.png')
    signs = Image.new('RGB', (2048, 2048), (30, 54, 66))
    pen = ImageDraw.Draw(signs)
    for floor in range(1, 5):
        for j in range(28):
            number = floor*100+j+1
            index = (floor-1)*28+j
            x, y = index%8*256, index//8*128
            pen.rectangle((x+6,y+6,x+249,y+121), outline=(196,185,140), width=3)
            pen.text((x+128,y+62), str(number) if j != 27 else f'{floor}F  ↕', font=font(78),
                     fill=(228,229,218), anchor='mm')
    signs.save(folder/'teaching_numbers.png')
    for i, (_, title, lines) in enumerate(LESSONS):
        im = Image.new('RGB', (1024, 384), (124, 133, 125))
        draw = ImageDraw.Draw(im)
        draw.rectangle((14, 14, 1010, 370), fill=(28, 56+i%3*4, 50+i%4*3))
        draw.line((20, 355, 1005, 355), fill=(144, 152, 142), width=5)
        draw.line((648, 16, 648, 351), fill=(59, 86, 71), width=3)
        white, gold = (217, 225, 213), (225, 211, 135)
        draw.text((62, 45), title, font=font(38), fill=gold)
        for k, line in enumerate(lines):
            draw.text((62, 118+k*52), line, font=font(26), fill=white)
        if i in (0, 2):
            draw.line([(686,295),(971,295),(958,286)], fill=white, width=3)
            draw.line([(714,324),(714,54),(707,69)], fill=white, width=3)
            draw.line([(715,269),(829,176),(949,127 if i==2 else 78)], fill=gold, width=4)
            draw.text((733,45), 'v' if i else 'y', font=font(24), fill=white)
            draw.text((949,298), 't' if i else 'x', font=font(24), fill=white)
        elif i == 4:
            for r in (32, 61, 83, 96, 106):
                draw.ellipse((840-r*1.35,185-r,840+r,185+r), outline=gold, width=3)
        elif i == 7:
            for x in (688, 960):
                for y in (63, 308):
                    draw.line((x,y,824,185), fill=gold, width=2)
            draw.rectangle((747,116,901,254), outline=white, width=3)
        else:
            draw.text((825,112), '课后记录', font=font(32), fill=gold, anchor='mm')
            for k, line in enumerate(('整理本节笔记', '小组交换意见', '写下一个新问题')):
                draw.text((825,181+45*k), line, font=font(26), fill=white, anchor='mm')
        im.save(folder/f'lesson_{i}.png')


def _schoolbags(convert, make_mat):
    """Shared arrangements. Keep bags on the seats and leave walking lanes clear."""
    import bpy
    import math
    import random
    from campus_street_details import _Batch
    canvas = [make_mat('Mat_Classroom_Bag_' + name, color, .89) for name, color in
              [('Ink', (.018,.029,.054)), ('Pine', (.044,.086,.077)),
               ('Clay', (.178,.063,.048)), ('Tape', (.38,.39,.34))]]
    meshes = []
    for variant in range(8):
        rng = random.Random(9280 + variant)
        batch = _Batch(convert)
        for seat in rng.sample(range(12), 3 + variant%3):
            row, col = divmod(seat, 3)
            batch.at(490+6*col-(2.6 if row == 3 else 0), (764.2,769.7,777.6,781.9)[row], .521)
            x = .50 + .017*col
            fabric = canvas[rng.randrange(3)]
            height = rng.uniform(.368, .433)
            rings = []
            for t, radius in ((0,.85), (.045,1), (.56,1.01), (.83,.91), (.95,.71), (1,.38)):
                ring = []
                for i in range(12):
                    a = i*math.tau/12
                    ring.append(batch.vertex(x+.04*t+.095*radius*math.cos(a), .159*radius*math.sin(a), height*t))
                if rings:
                    batch.bridge(fabric,rings[-1],ring)
                rings.append(ring)
            batch.face(fabric,*reversed(rings[0]))
            batch.face(fabric,*rings[-1])
            for side in (-1,1):
                batch.tube(canvas[0], [(x+.08,side*.08,.07),(x+.132,side*.09,.22),
                                       (x+.119,side*.066,height*.84),(x+.06,side*.042,height*.95)],.013)
            batch.tube(canvas[0],[(x+.04,-.037,height-.008),(x+.04,-.029,height+.038),
                                  (x+.04,.029,height+.038),(x+.04,.037,height-.008)],.009)
            batch.box(fabric,x-.086,0,.126,.066,.234,.168,.025)
            batch.box(canvas[0],x-.119,0,.193,.009,.204,.012)
            batch.box(canvas[3],x-.12,-.046,.155,.009,.068,.024)
        mesh = bpy.data.meshes.new('SeatBags_%d' % variant)
        mesh.from_pydata(batch.verts,[],batch.faces)
        for material in batch.materials:
            mesh.materials.append(material)
        mesh.polygons.foreach_set('material_index', batch.indices)
        for face in mesh.polygons:
            face.use_smooth = len(face.vertices)==4
        mesh.update()
        meshes.append(mesh)
    return meshes


class _Run:
    """One local batch. Run/depth are R2 pixels, heights are already metres."""
    def __init__(self, convert, front, side, along_z=False):
        from campus_street_details import _Batch
        self.batch = _Batch(convert)
        self.front, self.side, self.along_z = front, side, along_z
        self.scale = (convert(1, 0, 0)-convert(0, 0, 0)).length

    def point(self, x, h, d):
        z = self.front + self.side*d
        return tuple(self.batch.convert(z, h, x) if self.along_z else self.batch.convert(x, h, z))

    def __call__(self, mat, x0, x1, h0, h1, d0, d1, bevel=0):
        x, z = (x0+x1)*.5, self.front+self.side*(d0+d1)*.5
        w, d = abs(x1-x0)*self.scale, abs(d1-d0)*self.scale
        if self.along_z:
            x, z, w, d = z, x, d, w
        self.batch.at(x, z, (h0+h1)*.5)
        self.batch.box(mat, 0, 0, 0, w, d, h1-h0, bevel)

    def upright(self, mat, x, d, h0, h1, half):
        # Ends are buried in the rails; omit both hidden caps on every picket.
        batch = self.batch
        xc, yc, _ = self.point(x, 0, d)
        rings = []
        for h in (h0, h1):
            start = len(batch.verts)
            batch.verts.extend((xc+u, yc+v, h) for u, v in
                               ((-half, -half), (half, -half), (half, half), (-half, half)))
            rings.append(range(start, start+4))
        batch.bridge(mat, *rings)

    def profile(self, mat, x0, x1, h, section):
        # CCW in (depth, height). Convert reverses plan Z; swapping axes for
        # the longitudinal bridges reverses it again. Extrude towards ring 1.
        batch = self.batch
        ends = sorted((x0, x1), reverse=(self.side > 0) != self.along_z)
        rings = []
        for x in ends:
            start = len(batch.verts)
            batch.verts.extend(self.point(x, h+y, d) for d, y in section)
            rings.append(range(start, len(batch.verts)))
        batch.face(mat, *reversed(rings[0]))
        batch.bridge(mat, *rings)
        batch.face(mat, *rings[1])

    def link(self, name, collection):
        self.batch.link(name, collection)
        # populate runs after UV projection and AO. Match the builder's metric
        # projection without importing its executable entry point.
        mesh = collection.objects[name].data
        uv = mesh.uv_layers.new(name='UVMap').data
        scales = [1. / m.get('tile_m', 2.6) for m in mesh.materials]
        for face in mesh.polygons:
            x, y, z = map(abs, face.normal)
            u, v = (0, 1) if z >= max(x, y) else ((1, 2) if x > y else (0, 2))
            scale = scales[face.material_index]
            for i in face.loop_indices:
                p = mesh.vertices[mesh.loops[i].vertex_index].co
                uv[i].uv = p[u]*scale, p[v]*scale


def _room_front(box, trim, local, h, brick, rail, dark, pane):
    # The baked side walls return 2 px into the gallery. Terminate the
    # facing in those returns; the clerestories are already cut through 101.
    for l, r in ((480.55, 482.015), (489.985, 492.015), (499.985, 502.99), (509.01, 511.45)):
        box(brick, local(l), local(r), h+.073, h+3.405, -.04, .085)
    for l, r in ((482, 490), (492, 500)):
        a, b = local(l), local(r)
        box(brick, local(l-.03), local(r+.03), h+.07, h+2.525, -.03, .075)
        box(brick, local(l-.03), local(r+.03), h+3.185, h+3.41, -.03, .075)
        # Lined jambs, transom and projecting stone stool. A single sheet
        # avoids compounding alpha through the two skins of a glass box.
        for x, sign in ((l, 1), (r, -1)):
            box(rail, local(x-.02*sign), local(x+.13*sign), h+2.57, h+3.14, -.81, .105)
        box(rail, local(l-.08), local(r+.08), h+3.13, h+3.19, -.83, .14)
        box.profile(rail, local(l-.12), local(r+.12), h,
                    ((-.84, 2.515), (.23, 2.515), (.29, 2.535), (.29, 2.58), (-.84, 2.58)))
        box(dark, local(l+3.91), local(r-3.91), h+2.566, h+3.138, -.73, -.47)
        for y in (2.575, 3.103):
            trim(dark, local(l+.11), local(r-.11), h+y, h+y+.032, -.70, -.52)
        batch = box.batch
        start = len(batch.verts)
        batch.verts.extend(box.point(x, h+y, -.61) for x, y in
                           ((a, 2.58), (b, 2.58), (b, 3.13), (a, 3.13)))
        batch.face(pane, *range(start, start+4))

    # No threshold or extra door leaf. Leave the full 503..509 opening and
    # the pivot at depth -.9 clear, even on the mirrored, narrower rooms.
    box(brick, local(502.94), local(509.06), h+2.535, h+3.415, -.03, .075)
    for x, sign in ((503, -1), (509, 1)):
        box(dark, local(x+.012*sign), local(x+.35*sign), h+.075, h+2.57, -.10, .26)
        trim(rail, local(x+.04*sign), local(x+.15*sign), h+.079, h+2.54, -.62, .31)
    box.profile(dark, local(502.57), local(509.43), h,
                ((-.61, 2.51), (.27, 2.51), (.36, 2.54), (.36, 2.63), (-.61, 2.63)))
    # Backing only: the number atlas faces the gallery at +.15 px.
    centre = local(506)
    trim(dark, centre-1.24, centre+1.24, h+2.76, h+3.18, .06, .132)


def _rear_wall(box, trim, windows, start, end, h, brick, rail, dark):
    # Preserve 101's original sash, bars, sill books and open sky. Carry the
    # brick skin back into the baked wall (-27.50), not a floating veneer.
    box(brick, start-.06, end+.06, h+.05, h+1.035, -27.96, -27.44)
    box(brick, start-.06, end+.06, h+2.765, h+3.505, -27.96, -27.44)
    last = start-.09
    for a, b in sorted(windows):
        box(brick, last, a+.02, h+1.025, h+2.775, -27.985, -27.45)
        last = b-.02
        for x, sign in ((a, 1), (b, -1)):
            box(rail, x-.04*sign, x+.105*sign, h+1.054, h+2.72, -28.02, -27.31)
            trim(dark, x+.09*sign, x+.18*sign, h+1.055, h+2.705, -27.44, -27.26)
        box(rail, a-.14, b+.14, h+2.695, h+2.785, -28.13, -27.42)
        # Sloping precast nose joins the existing 1.06 m sill. The dark
        # recessed drip under its lip stays outside the daylight opening.
        box.profile(rail, a-.24, b+.24, h,
                    ((-28.34, .96), (-27.55, .96), (-27.55, 1.057), (-28.34, 1.026)))
        trim(dark, a-.14, b+.14, h+.935, h+.97, -28.24, -28.13)
    box(brick, last, end+.09, h+1.025, h+2.775, -27.985, -27.45)


def _guard(box, trim, a, b, h, d, rail, dark, curb):
    """Open panel between columns. The curb, standards and cap stay at distance."""
    box(curb, a, b, h-.012, h+.205, d-.23, d+.23)
    box.profile(dark, a+.015, b-.015, h,
                ((d-.185, 1.045), (d+.185, 1.045), (d+.185, 1.098),
                 (d+.135, 1.116), (d-.135, 1.116), (d-.185, 1.098)))
    trim(rail, a+.025, b-.025, h+.234, h+.276, d-.115, d+.115)
    n = max(1, math.ceil((b-a)/4.3))
    divisions = max(1, math.ceil((b-a-.23)/(n*.86)))
    for j in range(n*divisions+1):
        x = a+.115+(b-a-.23)*j/(n*divisions)
        if j % divisions == 0:
            box.upright(rail, x, d, h+.19, h+1.058, .027)
        else:
            trim.upright(rail, x, d, h+.263, h+1.052, .014)


def _gallery(box, trim, edges, end, h, floor, layout, stone, brick, rail, dark):
    start = edges[0]
    box(stone, start-.18, end+.18, h-.16, h+.078, -28, 7.6)
    # Recessed soffit and downstand beams; the outboard lip stays inside
    # the WS/ES board planes (7.6 + .48 px) and the roof signs (+8 px).
    box(brick, start-.08, end+.08, h+3.49, h+3.905, -28.01, 7.56)
    box.profile(rail, start-.12, end+.12, h,
                ((6.09, 3.245), (7.65, 3.245), (7.86, 3.34),
                 (7.86, 3.57), (6.09, 3.57)))
    box(rail, start-.14, end+.14, h+3.79, h+4.02, 7.54, 7.91)
    trim(dark, start, end, h+3.735, h+3.80, 7.53, 7.75)
    box(rail, start-.10, end+.10, h+3.70, h+3.96, -28.25, -27.91)
    for x in (*edges, end):
        box(brick, x-.52, x+.52, h+.065, h+3.32, 6.15, 7.54, .022)
        box(rail, x-.69, x+.69, h+3.10, h+3.305, 5.99, 7.70, .035)
        box(stone, x-.59, x+.59, h+.07, h+.34, 6.08, 7.63, .028)
        trim(rail, x-.41, x+.41, h+3.285, h+3.53, -.015, 6.12)
    if floor:
        spans = [(a+.49, b-.49) for a, b in zip(edges, [*edges[1:], end])]
        # Only WM and EM meet a longitudinal deck on their gallery side.
        # The survey ends 0.4 px shy of the slab and uses a different rise.
        if floor <= len(_LINK_LEVELS):
            for _, l, r, back, front in layout['links']:
                d = (front-box.front)*box.side
                if front-back <= r-l or not 7.6 <= d <= 8.1 or r <= start or l >= end:
                    continue
                left, right = max(start, l)+1, min(end, r)-1
                spans = [(u, v) for a, b in spans for u, v in
                         ((a, min(b, left)), (max(a, right), b)) if v-u > .4]
                rise = _LINK_LEVELS[floor-1]*layout['uniformScale']-h
                box.profile(stone, left+.025, right-.025, h,
                            ((7.39, -.041), (d+.19, -.041), (d+.19, rise+.006), (7.39, .084)))
        for a, b in spans:
            _guard(box, trim, a, b, h+.078, 7.27, rail, dark, stone)
        # Short returns only upstairs; the ground-level passage stays open.
        for x in (start+.20, end-.20):
            box(stone, x-.21, x+.21, h+.071, h+.287, -.05, 6.12)
            box(dark, x-.16, x+.16, h+1.12, h+1.194, -.03, 6.19)
            for j in range(8):
                z = .31+.78*j
                box.upright(rail, x, z, h+.27, h+1.14, .021)


def _roof(box, start, end, h, stone, rail, dark):
    box(stone, start-.19, end+.19, h-.18, h+.255, -28.18, 7.72)
    for d, sign in ((7.72, 1), (-28.18, -1)):
        box(rail, start-.24, end+.24, h+.21, h+.41, d-.31*sign, d+.17*sign)
        box(dark, start-.32, end+.32, h+.40, h+.465, d-.38*sign, d+.24*sign)
    for x in (start, end):
        box(rail, x-.235, x+.235, h+.215, h+.405, -27.92, 7.46)
        box(dark, x-.29, x+.29, h+.395, h+.46, -27.86, 7.40)


_LINK_LEVELS = (3.85, 7.70)


def _open_link_guards(obj, layout):
    """Remove only lab/campus.py:link's two lower warm parapets per deck.

    Preserve the baked L mesh, piers, peach decks, attic and white canopy.
    The old unbroken guards also ran straight across the two elbow openings.
    """
    import bmesh
    bm = bmesh.new()
    try:
        bm.from_mesh(obj.data)
        fac = layout['uniformScale']
        old = []
        for face in bm.faces:
            if obj.data.materials[face.material_index].name.split('.')[0] != 'warm':
                continue
            heights = [(obj.matrix_world @ v.co).z / fac for v in face.verts]
            if any(min(heights) >= y-.001 and max(heights) <= y+.891 for y in _LINK_LEVELS):
                old.append(face)
        if sum(len(f.verts)-2 for f in old) != len(layout['links'])*2*len(_LINK_LEVELS)*12:
            raise ValueError('Unexpected L parapet topology; refusing to overlap R2 guards')
        bmesh.ops.delete(bm, geom=old, context='FACES')
        bm.to_mesh(obj.data)
    finally:
        bm.free()


def _links(collection, layout, convert, rail, dark, curb):
    import bpy
    _open_link_guards(bpy.data.objects['L'], layout)
    fac = layout['uniformScale']
    for key, l, r, b, f in layout['links']:
        along = f-b > r-l
        start, end, low, high = (b, f, l, r) if along else (l, r, b, f)
        box, trim = (_Run(convert, 0, 1, along) for _ in range(2))
        # Exact support centres used both by the survey and teaching collision.
        n = math.ceil((end-start)/16)
        posts = [start+(.025+.95*i/n)*(end-start) for i in range(n+1)]
        for edge, sign in ((low, -1), (high, 1)):
            centre = edge-sign
            spans = [(start, end)]
            if along:
                # Only the inner side of the long arm meets the cross-arm.
                for _, x0, x1, z0, z1 in layout['links']:
                    if x1-x0 > z1-z0 and edge in (x0, x1):
                        # Stop the lips at the cross-arm's projecting fascia.
                        spans = [(start, z0-.29), (z1+.29, end)]
            for x in posts:
                box(curb, x-.74, x+.74, .01, .32, centre-.74, centre+.74, .035)
                for y in (*_LINK_LEVELS, 11.55):
                    soffit = (y-.28)*fac
                    box(rail, x-.85, x+.85, soffit-.18, soffit+.02,
                        centre-.84, centre+.84, .042)
            for a, z in spans:
                if z <= a:
                    continue
                for y in (*_LINK_LEVELS, 11.55):
                    h = y*fac
                    box(rail, a, z, h-.245, h-.048, edge-.09*sign, edge+.28*sign)
                    trim(dark, a+.02, z-.02, h-.319, h-.236, edge-.05*sign, edge+.16*sign)
                box(dark, a, z, 12.45*fac-.06, 12.45*fac+.03, edge-.06*sign, edge+.22*sign)
                # Break at pillars rather than threading a second rail through them.
                for left, right in zip([start]+[x+.64 for x in posts],
                                       [x-.64 for x in posts]+[end]):
                    u, v = max(a, left), min(z, right)
                    if v-u > .40:
                        for y in _LINK_LEVELS:
                            _guard(box, trim, u, v, y*fac, edge-.49*sign, rail, dark, curb)
        box.link(f'Arch_{key}_Edges', collection)
        trim.link(f'ArchMid_{key}_Rails', collection)


def populate(collection, layout, convert, signs, load_img, make_mat):
    import bpy
    from mathutils import Matrix
    from campus_landscape import _Surface
    from campus_foliage import _material
    source = [o for o in collection.objects if o.name.startswith(('Classroom_', 'Classroom101_', 'Door_Classroom1'))]
    assert {'Classroom_StudyDetails', 'Classroom101_Interior', 'Classroom_Chalkboard', 'Door_Classroom1'} <= {o.name for o in source}
    # Only remove the solid survey proxies after the original room has been baked.
    for obj in list(bpy.context.scene.objects):
        if obj.type == 'MESH' and obj.name.split('.')[0] in ('W','E'):
            bpy.data.objects.remove(obj, do_unlink=True)

    stone = bpy.data.materials['slab']
    brick = bpy.data.materials['front_brick']
    rail = make_mat('Mat_TeachingRail', (.42,.45,.45), .54, .22)
    dark = make_mat('Mat_TeachingTrim', (.06,.076,.085), .51, .40)
    lift = make_mat('Mat_TeachingLift', (.27,.30,.31), .39, .48)
    numbers = _material('Mat_TeachingNumber', (.2,.3,.4), load_img(signs/'teaching_numbers.png'))
    boards = [_material('Mat_Lesson_%d'%i, (.05,.1,.08), load_img(signs/f'lesson_{i}.png')) for i in range(len(LESSONS))]
    pane = bpy.data.materials.get('Mat_FacadePane')
    if pane is None:
        pane = make_mat('Mat_FacadePane', (0.14, 0.20, 0.38), 0.08, 0.45, double_sided=True)
        pane.node_tree.nodes.get('Principled BSDF').inputs['Alpha'].default_value = 0.46
        if hasattr(pane, 'blend_method'):
            pane.blend_method = 'BLEND'
    bag_meshes = _schoolbags(convert, make_mat)
    board_meshes = []
    for material in boards:
        mesh = bpy.data.objects['Classroom_Chalkboard'].data.copy()
        mesh.materials.clear()
        mesh.materials.append(material)
        board_meshes.append(mesh)

    _links(collection, layout, convert, rail, dark, stone)
    reference = convert(496, 0, 787)
    count = 0
    for block in PLAN['blocks']:
        key, side = block['key'], block['side']
        edges, front = block['edges'], block['front']
        end = layout['blocks'][key]['rect'][1]
        box = _Run(convert, front, side)
        trim = _Run(convert, front, side)
        signs_batch = _Surface()

        def plate(x, y, code):
            index = (code//100-1)*28+code%100-1
            u, v = (index%8)/8, 1-(index//8+1)/16
            pts = [tuple(convert(x+side*sx, y+sy, front+side*.15)) for sx,sy in
                   ((-1.18,-.19),(1.18,-.19),(1.18,.19),(-1.18,.19))]
            signs_batch.quad(pts, (u+.0008,v+.0008,u+.1242,v+.0617), (1,1,1), (1,1,1))

        for floor in range(PLAN['floors']):
            h = PLAN['floor_height']*floor
            _gallery(box, trim, edges, end, h, floor, layout, stone, brick, rail, dark)
            windows = []
            # Lift landing at the east end of each corridor.
            cx = (edges[-1]+end)/2
            box(brick,edges[-1]-.03,end,h+.07,h+3.50,-27.95,0)
            box(dark,cx-2.9,cx+2.9,h+.075,h+2.52,-.02,.10)
            for n in (-1,1):
                box(lift,cx+n*.056,cx+n*2.63,h+.10,h+2.40,.11,.14)
            box(dark,cx+3.5,cx+3.88,h+1.1,h+1.50,-.02,.26)
            plate(cx, h+2.88, floor*100+128)
            for i, suffix in enumerate(block['rooms']):
                a, b = edges[i], edges[i+1]
                sx, mid = (b-a)/33, (a+b)/2
                number = (floor+1)*100+suffix
                origin = convert(mid, h, front)
                mat = Matrix.Translation(origin) @ Matrix.Diagonal((sx*side,side,1.,1.)) @ Matrix.Translation(-reference)
                prefix = 'Classroom_' if number == 101 else f'Classroom_{number}_'
                bags = bpy.data.objects.new(prefix+'Schoolbags', bag_meshes[(suffix*5+floor*3+i)%8])
                bags.matrix_world = mat
                collection.objects.link(bags)
                for original in source:
                    # Reuse the baked 101, including its original door and teaching props.
                    if number == 101:
                        continue
                    copy = original.copy()
                    if original.name == 'Door_Classroom1':
                        copy.name = f'TeachingDoor_{number}'
                    elif original.name == 'Classroom101_Interior':
                        copy.name = f'TeachingShell_{number}'
                    else:
                        copy.name = f'Classroom_{number}_' + original.name.removeprefix('Classroom_')
                    if original.name == 'Classroom_Chalkboard':
                        copy.data = board_meshes[lesson_index(number)]
                    copy.matrix_world = mat @ original.matrix_world
                    collection.objects.link(copy)
                # Use the same X transform as the baked room, including the
                # original (identity) 101. Sort each mirrored opening in plan.
                def local(x):
                    return mid+side*(x-496)*sx
                _room_front(box, trim, local, h, brick, rail, dark, pane)
                plate(local(506), h+2.97, number)
                for l, r in ((486, 495), (498, 507)):
                    windows.append(sorted((local(l), local(r))))
                count += 1
            _rear_wall(box, trim, windows, edges[0], edges[-1], h, brick, rail, dark)
        roof = PLAN['floors']*PLAN['floor_height']
        _roof(box, edges[0], end, roof, stone, rail, dark)
        box(brick, edges[0]-.15, edges[0]+.12, .0, roof-.12, -27.94, .04)
        box.link(f'TeachingWing_{key}', collection)
        trim.link(f'ArchMid_{key}_Gallery', collection)
        signs_batch.link(f'Sign_Teaching_{key}', collection, numbers)
    print('Teaching rooms with independent doors:',count)
    assert count == 108
