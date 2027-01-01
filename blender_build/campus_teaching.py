"""Registered teaching blocks. The schedule and numbering are illustrative.

The same JSON drives baked mesh placement, door pivots, walking and wayfinding.
"""
import json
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


def populate(collection, layout, convert, signs, load_img, make_mat):
    import bpy
    from mathutils import Matrix
    from campus_street_details import _Batch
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

    scale = (convert(1,0,0)-convert(0,0,0)).length
    reference = convert(496, 0, 787)
    count = 0
    for block in PLAN['blocks']:
        key, side = block['key'], block['side']
        edges, front = block['edges'], block['front']
        end = layout['blocks'][key]['rect'][1]
        section, signs_batch = _Batch(convert), _Surface()

        def box(mat, x0, x1, y0, y1, d0, d1):
            section.at((x0+x1)/2, front+side*(d0+d1)/2, (y0+y1)/2)
            section.box(mat, 0,0,0, abs(x1-x0)*scale, abs(d1-d0)*scale, y1-y0)

        def plate(x, y, code):
            index = (code//100-1)*28+code%100-1
            u, v = (index%8)/8, 1-(index//8+1)/16
            pts = [tuple(convert(x+side*sx, y+sy, front+side*.15)) for sx,sy in
                   ((-1.18,-.19),(1.18,-.19),(1.18,.19),(-1.18,.19))]
            signs_batch.quad(pts, (u+.0008,v+.0008,u+.1242,v+.0617), (1,1,1), (1,1,1))

        for floor in range(PLAN['floors']):
            h = PLAN['floor_height']*floor
            box(stone, edges[0],end,h-.16,h+.078,-28,7.6)
            box(brick, edges[0],end,h+3.43,h+3.90,-28,7.6)
            box(rail, edges[0],end,h+3.77,h+3.98,7.55,7.87)
            if floor:
                box(rail, edges[0],end,h+.08,h+.34,7.1,7.55)
                box(dark, edges[0],end,h+1.13,h+1.20,7.05,7.55)
                for i in range(round((end-edges[0])/1.8)):
                    bx = edges[0]+i*1.8
                    box(rail, bx,bx+.16,h+.3,h+1.16,7.2,7.38)
                for bx in (edges[0],end-.4):
                    box(rail,bx,bx+.4,h+.08,h+1.18,0,7.55)
            for bx in [*edges, end]:
                box(brick,bx-.52,bx+.52,h+.075,h+3.45,6.15,7.54)
            # Lift landing at the east end of each corridor.
            cx = (edges[-1]+end)/2
            box(brick,edges[-1],end,h+.07,h+3.45,-28,0)
            box(dark,cx-2.9,cx+2.9,h+.08,h+2.52,0,.10)
            for n in (-1,1):
                box(lift,cx+n*.056,cx+n*2.63,h+.10,h+2.40,.11,.14)
            box(dark,cx+3.5,cx+3.88,h+1.1,h+1.50,0,.26)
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
                # Per-bay facade skin, leaving the true 1.90 m template opening clear.
                def local(x):
                    return mid+side*(x-496)*sx
                box(brick,local(509),local(512.5),h+.08,h+3.44,0,.08)
                for bottom,top in ((.08,2.53),(3.18,3.44)):
                    box(brick,local(479.5),local(503),h+bottom,h+top,0,.08)
                for l,r in ((479.5,482),(490,492),(500,503)):
                    box(brick,local(l),local(r),h+2.53,h+3.18,0,.08)
                for l,r in ((482,490),(492,500)):
                    box(pane,local(l),local(r),h+2.53,h+3.18,-.30,-.24)
                    for x in (l,l+4,r):
                        box(dark,local(x-.1),local(x+.1),h+2.53,h+3.18,-.35,.02)
                    for y in (2.53,3.16):
                        box(rail,local(l-.14),local(r+.14),h+y,h+y+.05,-.4,.22)
                box(brick,local(503),local(509),h+2.53,h+3.44,0,.08)
                for l,r in ((502.65,503),(509,509.35)):
                    box(dark,local(l),local(r),h+.08,h+2.61,.08,.28)
                box(dark,local(502.65),local(509.35),h+2.52,h+2.63,.08,.28)
                plate(local(506), h+2.97, number)
                # Keep the north windows open. Add reveals and an exterior brick apron.
                for l,r in ((479.5,486),(495,498),(507,512.5)):
                    box(brick,local(l),local(r),h+1.05,h+2.75,-27.85,-27.53)
                for low,high in ((.08,1.05),(2.75,3.45)):
                    box(brick,a,b,h+low,h+high,-27.85,-27.53)
                count += 1
        box(stone,edges[0],end,16.03,16.47,-28,7.7)
        box(dark,edges[0]-.15,end+.15,16.44,16.59,7.60,8.02)
        box(dark,edges[0]-.15,end+.15,16.44,16.59,-28.32,-27.95)
        box(brick,edges[0],edges[0]+.35,.0,16.40,-28,0)
        section.link(f'TeachingWing_{key}', collection)
        signs_batch.link(f'Sign_Teaching_{key}', collection, numbers)
    print('Teaching rooms with independent doors:',count)
    assert count == 108
