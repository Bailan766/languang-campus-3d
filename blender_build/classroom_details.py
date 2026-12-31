"""Photo 71–74 details in the original R2 classroom. All prop dimensions in metres."""
import math


class _RoomMesh:
    """Batch the props in one mesh; only the unfolded exercise pages need authored UVs."""
    def __init__(self):
        self.vertices = []
        self.faces = []
        self.materials = []
        self.page_uv = {}

    def face(self, material, indices):
        self.faces.append(tuple(indices))
        self.materials.append(material)

    def solid(self, material, rings):
        # CCW rings from bottom to top. A changing radius/inset forms lips and bevels.
        start = len(self.vertices)
        n = len(rings[0])
        self.face(material, reversed(range(start, start+n)))
        self.vertices.extend(rings[0])
        for ring in rings[1:]:
            self.vertices.extend(ring)
            for i in range(n):
                a, b = start+i, start+(i+1) % n
                self.face(material, (a, b, b+n, a+n))
            start += n
        self.face(material, range(start, start+n))

    def board(self, material, x, y, bottom, top, depth, width, angle=0, corner=0):
        a, b = depth / 2, width / 2
        c, s = math.cos(angle), math.sin(angle)
        if corner:
            r = corner
            profile = [(-a+r,-b), (a-r,-b), (a,-b+r), (a,b-r),
                       (a-r,b), (-a+r,b), (-a,b-r), (-a,-b+r)]
        else:
            profile = [(-a,-b), (a,-b), (a,b), (-a,b)]
        self.solid(material, [[(x+c*u-s*v, y+s*u+c*v, z) for u, v in profile]
                              for z in (bottom, top)])

    def turned(self, material, x, y, profile, sides=10):
        self.solid(material, [[(x+r*math.cos(i*math.tau/sides), y+r*math.sin(i*math.tau/sides), z)
                               for i in range(sides)] for z, r in profile])

    def open_book(self, x, y, z):
        # Page arches meet at a recessed spine; top of the text faces the front (-X).
        self.board('paper', x, y, z, z+0.009, 0.251, 0.377)
        strips = [(-0.19, 0.011), (-0.08, 0.024), (-0.025, 0.026), (0, 0.012),
                  (0.025, 0.026), (0.08, 0.022), (0.19, 0.010)]
        for i, (offset, rise) in enumerate(strips):
            for dx in (0.126, -0.126):
                self.vertices.append((x+dx, y+offset, z+rise))
                self.page_uv[len(self.vertices)-1] = (0.5+offset/0.38, float(dx < 0))
            if i:
                a = len(self.vertices)-4
                self.face('workbook', (a, a+2, a+3, a+1))


def _desk(mesh, x, y, index):
    box = mesh.board
    # Open towards the pupil (+X); a separate rounded cobalt lip surrounds the laminate.
    box('blue', x, y, 0.793, 0.819, 0.56, 0.84, corner=0.027)
    box('oak', x, y, 0.819, 0.823, 0.536, 0.814, corner=0.02)
    box('steel', x, y, 0.614, 0.628, 0.49, 0.744)
    box('steel', x-0.238, y, 0.628, 0.793, 0.014, 0.716)
    for side in (-1, 1):
        box('steel', x, y+side*0.365, 0.628, 0.793, 0.49, 0.014)
        for dx in (-0.2, 0.2):
            box('steel', x+dx, y+side*0.34, 0.08, 0.614, 0.032, 0.032)
        box('steel', x, y+side*0.34, 0.18, 0.205, 0.368, 0.025)
    # A few notebooks stored within the desk, not on every shelf.
    if index % 3:
        box('paper', x+0.075, y-0.09, 0.628, 0.678, 0.29, 0.25, 0.03)
        box('sage', x+0.075, y-0.09, 0.678, 0.683, 0.295, 0.255, 0.03)
    chair = x+0.50+0.017*(index % 3)
    box('blue', chair, y, 0.494, 0.516, 0.36, 0.40, corner=0.027)
    box('oak', chair, y, 0.516, 0.521, 0.34, 0.38, corner=0.023)
    for side in (-1, 1):
        for dx in (-0.14, 0.14):
            box('steel', chair+dx, y+side*0.157, 0.08, 0.494, 0.024, 0.024)
        box('steel', chair+0.14, y+side*0.157, 0.521, 0.91, 0.024, 0.024)
    box('oak', chair+0.164, y, 0.75, 0.943, 0.024, 0.405)

    side = 1 if index % 2 else -1
    z = 0.823
    for n in range(2+index % 4):
        a = math.sin(index*5+n*2)*0.09
        h = 0.014+0.006*((index+n) % 3)
        bx, by = x-0.03+n*0.004, y+side*0.277
        box('paper', bx, by, z, z+h, 0.248, 0.173, a)
        box(('rust', 'blue', 'sage')[(index+n) % 3], bx, by, z+h, z+h+0.003, 0.255, 0.179, a)
        z += h+0.003
    if index % 4 != 3:
        mesh.open_book(x+0.086, y-side*0.095, 0.823)
    box('ink', x-0.103, y-side*0.093, 0.823, 0.833, 0.011, 0.146, 0.19*side)
    if index % 3 != 1:
        lid = 1.032+0.015*(index % 4)
        mesh.turned(('sage', 'steel', 'paper', 'rust')[index % 4], x-0.18, y-side*0.328,
                    [(0.823, 0.033), (0.834, 0.04), (lid-0.014, 0.04), (lid, 0.035)])
        mesh.turned('ink', x-0.18, y-side*0.328, [(lid, 0.038), (lid+0.028, 0.038)])


def _windows(mesh, point):
    box = mesh.board
    for left, right in ((486, 495), (498, 507)):
        x, y, _ = point((left+right)/2, 0, 760.15)
        span = point(right, 0, 760.15).x-point(left, 0, 760.15).x
        box('tile', x, y-0.065, 1.05, 1.088, span+0.09, 0.45)
        # Leave bays open to Cycles sky lights. Fine grille stands behind the sliding sash.
        for n in range(1, 16):
            box('steel', x+span*(n/16-0.5), y+0.095, 1.088, 2.75, 0.013, 0.016)
        for n in range(5):
            box('tile', x+(span-0.046)*(n/4-0.5), y, 1.088, 2.75, 0.046, 0.064)
        for h in (1.09, 1.77, 2.683):
            box('tile', x, y-0.048, h, h+0.065, span, 0.032)
        # Two groups of sill books and a short ribbed radiator below each window.
        for i in range(5):
            box(('sage', 'paper', 'rust')[i % 3], x-1.02+i*0.04, y-0.174,
                1.088, 1.33+0.018*(i % 3), 0.036, 0.162)
        for i in range(16):
            box('steel', x+(i-7.5)*0.074, y-0.223, 0.20, 0.84, 0.055, 0.119, corner=0.012)
        for h in (0.245, 0.766):
            box('steel', x, y-0.223, h, h+0.036, 1.21, 0.028)


def _ceiling(mesh, point):
    for px in (487.5, 496.5, 505.5):
        for pz in (767.5, 780.5):
            x, y, _ = point(px, 0, pz)
            for dx in (-0.465, 0.465):
                mesh.board('steel', x+dx, y, 3.089, 3.38, 0.008, 0.008)
            mesh.board('tile', x, y, 3.04, 3.089, 1.2, 0.21)
            mesh.board('light', x, y, 3.032, 3.04, 1.152, 0.19)
    for ix, px in enumerate((491, 502)):
        for iz, pz in enumerate((770, 779)):
            x, y, _ = point(px, 0, pz)
            mesh.turned('steel', x, y, [(2.99, 0.017), (3.38, 0.017)])
            mesh.turned('tile', x, y, [(2.863, 0.075), (2.88, 0.122), (2.952, 0.122), (2.99, 0.065)], 16)
            for blade in range(3):
                a = math.tau*blade/3+ix*0.35+iz*0.91
                mesh.board('tile', x+0.367*math.cos(a), y+0.367*math.sin(a),
                           2.914, 2.927, 0.536, 0.111, a, corner=0.019)


def _room_props(point):
    mesh = _RoomMesh()
    for row, pz in enumerate((764.2, 769.7, 777.6, 781.9)):
        for col, px in enumerate((490, 496, 502)):
            # The 1.90 m door sweeps 98 degrees, past the hinge line (503, 786.1).
            x, y, _ = point(px-(2.6 if row == 3 else 0), 0, pz)
            _desk(mesh, x, y, row*3+col)
    _windows(mesh, point)
    _ceiling(mesh, point)
    # Glazed tile cap over the existing dado. Split at the door, avoid the wall chart.
    for px in (480.735, 511.26):
        x, y, _ = point(px, 0, 772.9)
        mesh.board('tile', x, y, 1.06, 1.09, 0.084, 7.88)
    x, y, _ = point(491.65, 0, 785.02)
    mesh.board('tile', x, y, 1.06, 1.09, 6.88, 0.079)
    # The old two-metre cabinet obscured the blackboard. Keep storage below its lower edge.
    x, y, _ = point(510.26, 0, 774.5)
    mesh.board('oak', x, y, 0.08, 0.795, 0.508, 3.42, corner=0.012)
    mesh.board('oak', x-0.018, y, 0.795, 0.831, 0.55, 3.47, corner=0.017)
    for i in range(6):
        mesh.board('sage', x-0.265, y+(i-2.5)*0.56, 0.155, 0.755, 0.022, 0.55)
        mesh.board('steel', x-0.286, y+(i-2.5)*0.56+0.17, 0.58, 0.702, 0.022, 0.021)
    for i in range(3):
        x, y, _ = point(510.46, 0, 762.25+i*1.07)
        mesh.turned('water', x, y, [(0.08, 0.118), (0.101, 0.136), (0.146, 0.136),
                                   (0.160, 0.128), (0.411, 0.128), (0.43, 0.136),
                                   (0.464, 0.136), (0.529, 0.047), (0.56, 0.047)], 16)
        mesh.turned('blue', x, y, [(0.56, 0.049), (0.598, 0.049)])
    # Give the existing lectern monitor a real support and thin casing, behind its image.
    x, y, _ = point(484.8, 0, 774.5)
    mesh.board('ink', x-0.032, y, 1.135, 1.585, 0.046, 0.736, corner=0.007)
    mesh.board('steel', x-0.032, y, 1.08, 1.135, 0.038, 0.086)
    return mesh


def add_classroom_details(detail_col, px_to_blender_m, make_simple_mat, make_textured_plane, signs):
    import bpy

    # Existing Classroom101_Interior keeps its own 1024² wall/floor lightmap. These
    # fine props cast shadows into it but retain their materials and workbook UVs.
    props = _room_props(px_to_blender_m)
    materials = {
        'blue': make_simple_mat('Mat_Classroom_Cobalt', (0.032, 0.108, 0.38), 0.46),
        'oak': make_simple_mat('Mat_Classroom_Laminate', (0.56, 0.394, 0.245), 0.48),
        'steel': make_simple_mat('Mat_Classroom_Enamel', (0.285, 0.318, 0.326), 0.43, metallic=0.19),
        'ink': make_simple_mat('Mat_Classroom_Ink', (0.042, 0.054, 0.061), 0.42),
        'paper': make_simple_mat('Mat_Classroom_Paper', (0.755, 0.706, 0.596), 0.86),
        'rust': make_simple_mat('Mat_Classroom_Cloth', (0.34, 0.084, 0.052), 0.71),
        'sage': make_simple_mat('Mat_Classroom_Sage', (0.148, 0.257, 0.232), 0.63),
        'tile': make_simple_mat('Mat_Classroom_Glaze', (0.741, 0.708, 0.628), 0.38),
        'water': make_simple_mat('Mat_Classroom_Jug', (0.04, 0.155, 0.351), 0.24),
        'light': make_simple_mat('Mat_Classroom_Diffuser', (0.78, 0.76, 0.685), 0.50,
                                 emissive=(1.0, 0.96, 0.88), em_str=0.55),
        'workbook': make_simple_mat('Mat_Classroom_Exercises', (1, 1, 1), 0.86, double_sided=True),
    }
    nodes = materials['workbook'].node_tree
    tex = nodes.nodes.new('ShaderNodeTexImage')
    tex.image = bpy.data.images.load(str(signs / 'classroom_workbook.png'), check_existing=True)
    tex.image.pack()
    nodes.links.new(tex.outputs['Color'], nodes.nodes.get('Principled BSDF').inputs['Base Color'])
    mesh = bpy.data.meshes.new('Classroom_StudyDetails')
    mesh.from_pydata(props.vertices, [], props.faces)
    slots = {key: index for index, key in enumerate(materials)}
    for material in materials.values():
        mesh.materials.append(material)
    for poly, key in zip(mesh.polygons, props.materials):
        poly.material_index = slots[key]
    uv = mesh.uv_layers.new(name='UVMap')
    for loop in mesh.loops:
        if loop.vertex_index in props.page_uv:
            uv.data[loop.index].uv = props.page_uv[loop.vertex_index]
    mesh.update()
    obj = bpy.data.objects.new(mesh.name, mesh)
    obj['preserve_uv'] = True
    detail_col.objects.link(obj)
    # Facing west into the room; offset from the dado, not inside the rear wall.
    make_textured_plane('Classroom_DailyTaskBoard', signs / 'classroom_daily_task_board.png',
                        510.99, 1.58, 774.5, 4.0, 1.32, -90.0, detail_col, height_is_meters=True)
    make_textured_plane('Classroom_RearBanner', signs / 'classroom_rear_banner.png',
                        511.2, 2.62, 774.5, 4.8, 0.56, -90.0, detail_col, height_is_meters=True)
    print(f'Classroom 101: 12 desks, 4 fans, 6 pendants, {len(props.faces)} prop faces')
