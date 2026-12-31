"""Photo-referenced street furniture for the existing R2 campus GLB."""
import math
import random


# Original J group table centres, measured in the rectified R2 image.
TABLES = [(407 + i * 27, 843) for i in range(7)] + [(995 + i * 25, 848) for i in range(8)]
STONE_SETS = ((662, 744), (902, 744), (696, 842), (866, 842))
WATER_STATIONS = ((644, 725), (918, 725), (712, 818), (852, 818))
NOTICES = ((702, 840, 90), (861, 840, -90), (528, 796, 0), (1040, 808, 0))
# Leave both bike shed badge pickups and the playable scooter at (540, 795) free.
PARKED = ((385, 845, -9), (389, 845, 6), (1153, 845, -5), (1157, 845, 12))
COURT_Y = 0.005347
PLAZA_Y = 0.106945


class _Batch:
    """Build each material group in metres around a movable Blender-space origin."""
    def __init__(self, px_to_blender_m):
        self.convert = px_to_blender_m
        self.verts = []
        self.faces = []
        self.materials = []
        self.indices = []

    def at(self, x, z, ground, angle=0):
        self.x, self.y, self.z = self.convert(x, ground, z)
        self.c = math.cos(math.radians(angle))
        self.s = math.sin(math.radians(angle))

    def vertex(self, x, y, z):
        self.verts.append((self.x + self.c*x - self.s*y, self.y + self.s*x + self.c*y, self.z + z))
        return len(self.verts) - 1

    def face(self, material, *indices):
        if material not in self.materials:
            self.materials.append(material)
        self.faces.append(indices)
        self.indices.append(self.materials.index(material))

    def box(self, material, x, y, z, w, d, h, bevel=0):
        # Clipped plan corners keep the seat, stone and worktop silhouettes off a square grid.
        a, b = w/2, d/2
        outline = [(-a, -b), (a, -b), (a, b), (-a, b)]
        if bevel:
            r = min(bevel, a*0.9, b*0.9)
            outline = [(-a+r, -b), (a-r, -b), (a, -b+r), (a, b-r),
                       (a-r, b), (-a+r, b), (-a, b-r), (-a, -b+r)]
        rings = [[self.vertex(x+u, y+v, height) for u, v in outline] for height in (z-h/2, z+h/2)]
        self.face(material, *reversed(rings[0]))
        self.face(material, *rings[1])
        self.bridge(material, *rings)

    def bridge(self, material, start, end):
        for i in range(len(start)):
            self.face(material, start[i-1], start[i], end[i], end[i-1])

    def tube(self, material, path, radius, sides=6, closed=False):
        # Parallel transport the cross section along curved supports, baskets and tyres.
        def unit(v):
            length = math.hypot(*v)
            return tuple(a/length for a in v)

        def cross(a, b):
            return (a[1]*b[2] - a[2]*b[1], a[2]*b[0] - a[0]*b[2], a[0]*b[1] - a[1]*b[0])

        rings = []
        for i, centre in enumerate(path):
            prev = path[i-1] if i or closed else centre
            nxt = path[(i+1) % len(path)] if closed or i+1 < len(path) else centre
            tangent = unit(tuple(a-b for a, b in zip(nxt, prev)))
            if not i:
                u = (1, 0, 0) if abs(tangent[0]) < 0.9 else (0, 1, 0)
            v = unit(cross(tangent, u))
            u = cross(v, tangent)
            ring = []
            for j in range(sides):
                angle = j * math.tau / sides
                dx, dy = radius*math.cos(angle), radius*math.sin(angle)
                ring.append(self.vertex(*(p + a*dx + b*dy for p, a, b in zip(centre, u, v))))
            if rings:
                self.bridge(material, rings[-1], ring)
            rings.append(ring)
        if closed:
            self.bridge(material, rings[-1], rings[0])
        else:
            self.face(material, *reversed(rings[0]))
            self.face(material, *rings[-1])

    def link(self, name, collection):
        import bpy
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.verts, [], self.faces)
        for mat in self.materials:
            mesh.materials.append(mat)
        mesh.polygons.foreach_set('material_index', self.indices)
        mesh.update()
        collection.objects.link(bpy.data.objects.new(name, mesh))
        print(f'{name}: {len(self.verts)} vertices, {len(self.materials)} material batches')


def _remove_table_proxies(obj, convert):
    """Remove only the three original cuboids per R2 table, preserving lamps and garden geometry."""
    import bmesh
    centres = [convert(x, 0, z) for x, z in TABLES]
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    old = []
    for face in bm.faces:
        name = obj.data.materials[face.material_index].name.split('.')[0]
        if name not in ('slate', 'aqua', 'white'):
            continue
        x, y, h = obj.matrix_world @ face.calc_center_median()
        if -0.01 <= h <= 1.16 and any(abs(x-u) < 0.88 and abs(y-v) < 1.46 for u, v, _ in centres):
            old.append(face)
    if sum(len(f.verts)-2 for f in old) != 36 * len(TABLES):
        bm.free()
        raise ValueError('Unexpected R2 J table geometry; refusing to overlap or remove unrelated objects')
    bmesh.ops.delete(bm, geom=old, context='FACES')
    bm.to_mesh(obj.data)
    bm.free()


def _paving_material(make_mat, name, tile, brick):
    """Pack a repeatable albedo + joint normal pair; metric UVs are assigned by the parent builder."""
    import bpy
    import numpy as np
    mat = make_mat(name, (0.4, 0.4, 0.4), roughness=0.86)
    mat['tile_m'] = tile
    tree = mat.node_tree
    bsdf = tree.nodes.get('Principled BSDF')
    size = 768 if brick else 512
    rng = np.random.default_rng(64 if brick else 49)
    y, x = (np.indices((size, size), dtype=np.float32) + 0.5) / size
    rows, cols = (20, 10) if brick else (1, 1)
    v = y * rows
    u = x * cols + (v.astype(int) % 2) * 0.5
    distance = np.minimum(abs((u+0.5) % 1 - 0.5) / cols, abs((v+0.5) % 1 - 0.5) / rows) * tile
    grain = rng.normal(0, 1, (size, size))
    joint = np.clip((distance + grain*0.00055) / (0.005 if brick else 0.009), 0, 1)
    variation = rng.uniform(0.84, 1.14, (rows, cols))[v.astype(int), u.astype(int) % cols]
    shade = (0.21 if brick else 0.35) * (variation + 0.05 * grain) * (0.47 + 0.53*joint)
    rgba = np.ones((size, size, 4), dtype=np.float32)
    rgba[:, :, :3] = shade[:, :, None] * (1.03, 1.0, 0.95)

    def texture(suffix, non_color):
        image = bpy.data.images.new(name + suffix, width=size, height=size, alpha=False)
        if non_color:
            image.colorspace_settings.name = 'Non-Color'
        image.pixels.foreach_set(rgba.ravel())
        image.update()
        image.pack()
        node = tree.nodes.new('ShaderNodeTexImage')
        node.image = image
        return node.outputs['Color']

    tree.links.new(texture('_Color', False), bsdf.inputs['Base Color'])
    for axis in (0, 1):
        slope = (np.roll(joint, 1, axis) - np.roll(joint, -1, axis)) * size/tile
        rgba[:, :, 1-axis] = 0.5 + 0.00085*slope
    rgba[:, :, 2] = 1.0
    normal = tree.nodes.new('ShaderNodeNormalMap')
    tree.links.new(texture('_Normal', True), normal.inputs['Color'])
    tree.links.new(normal.outputs['Normal'], bsdf.inputs['Normal'])
    return mat


def _resurface_paths(obj, convert, make_mat):
    # Change existing G top faces in place. No overlaid mesh or change to road/footpath heights.
    mesh = obj.data
    origin = convert(0, 0, 0)
    scale = convert(1, 0, 0).x - origin.x
    brick = len(mesh.materials)
    mesh.materials.append(_paving_material(make_mat, 'Pave_StreetBond', 2.4, True))
    mesh.materials.append(_paving_material(make_mat, 'Pave_ConcreteJoint', 3.0, False))
    for face in mesh.polygons:
        if mesh.materials[face.material_index].name.split('.')[0] != 'pave':
            continue
        x, y, height = obj.matrix_world @ face.center
        px, pz = (x-origin.x)/scale, (origin.y-y)/scale
        if abs(height - COURT_Y) < 0.0005 and 620 < pz < 890 and (378 < px < 602 or 978 < px < 1194):
            face.material_index = brick
        elif 0.064 < height < 0.1 and (pz > 1078 or 678 < pz < 713 and 378 < px < 1194):
            face.material_index = brick + 1


def _table_tennis(batch, blue, red, white):
    for x, z in TABLES:
        batch.at(x, z, COURT_Y)
        batch.box(blue, 0, 0, 0.733, 1.525, 2.74, 0.054, 0.016)
        for sign in (-1, 1):
            batch.box(white, 0.747*sign, 0, 0.762, 0.018, 2.70, 0.004)
            batch.box(white, 0, 1.358*sign, 0.762, 1.492, 0.016, 0.004)
            # Curved tubular steel A-frames (photos 68, 77 and 78).
            for end in (-1, 1):
                batch.tube(red, [(0.55*sign, end*y, h) for y, h in
                                 ((1.05, 0.029), (0.96, 0.30), (0.80, 0.55), (0.57, 0.707))], 0.029)
            batch.tube(red, [(0.55*sign, -0.89, 0.40), (0.55*sign, 0.89, 0.40)], 0.017)
            batch.tube(red, [(-0.55, sign*0.85, 0.46), (0.55, sign*0.85, 0.46)], 0.022)
        batch.box(white, 0, 0, 0.762, 0.008, 2.70, 0.004)
        batch.box(red, 0, 0, 0.843, 1.59, 0.024, 0.158)
        batch.box(red, 0, 0, 0.93, 1.61, 0.037, 0.016)


def _stone_sets(batch, granite, base):
    for x, z in STONE_SETS:
        batch.at(x, z, PLAZA_Y)
        batch.box(granite, 0, 0, 0.745, 1.42, 0.81, 0.085, 0.025)
        for side in (-1, 1):
            batch.box(base, side*0.47, 0, 0.35, 0.17, 0.56, 0.70)
            batch.box(granite, 0, side*0.84, 0.427, 1.38, 0.37, 0.086, 0.022)
            for leg in (-0.45, 0.45):
                batch.box(base, leg, side*0.84, 0.193, 0.16, 0.29, 0.386)


def _stations(batch, steel, dark, green, base):
    for x, z in WATER_STATIONS:
        # The two outer kiosks are on the verge beside the paved plaza.
        ground = PLAZA_Y if 654 <= x <= 915 else 0.02
        batch.at(x, z, ground)
        batch.box(base, 0, 0, -0.06, 1.55, 1.05, 0.28, 0.04)
        batch.box(steel, 0, 0, 0.84, 1.08, 0.61, 1.52, 0.03)
        batch.box(green, 0, 0, 1.64, 1.24, 0.78, 0.08, 0.025)
        batch.box(dark, 0, -0.31, 1.02, 0.91, 0.035, 0.58)
        batch.box(steel, 0, -0.40, 0.74, 0.94, 0.20, 0.044)
        for dx in (-0.22, 0.22):
            batch.tube(steel, [(dx, -0.32, 1.21), (dx, -0.43, 1.21), (dx, -0.43, 1.13)], 0.015)
            batch.box(green, dx, -0.32, 1.44, 0.09, 0.025, 0.045)


def _notices(batch, steel, green, dark, plane, signs, detail_col):
    for i, (x, z, yaw) in enumerate(NOTICES):
        ground = PLAZA_Y if i < 2 else COURT_Y
        batch.at(x, z, ground, yaw)
        batch.box(dark, 0, 0, 1.38, 3.47, 0.096, 1.63)
        for dx in (-1.79, 1.79):
            batch.tube(steel, [(dx, 0, 0), (dx, 0, 2.31)], 0.041, 8)
            batch.box(steel, dx, 0, 0.044, 0.18, 0.18, 0.088)
        for h in (0.555, 2.205):
            batch.box(steel, 0, 0, h, 3.62, 0.112, 0.045)
        batch.box(green, 0, 0, 2.33, 3.95, 0.77, 0.059, 0.045)
        batch.box(steel, 0, -0.385, 2.30, 3.90, 0.025, 0.054)
        # make_textured_plane uses R2 pixels, so leave a 6 mm gap in front of the metal backing.
        metre_px = 1 / (batch.convert(1, 0, 0).x - batch.convert(0, 0, 0).x)
        plane(f'Bulletin_Face_{i}', signs / 'sign_bulletin.png', x + batch.s*0.054*metre_px,
              ground + 1.38, z + batch.c*0.054*metre_px, 3.41, 1.55, yaw, detail_col,
              emissive=0.18, height_is_meters=True)
        if i < 2:
            plane(f'Bulletin_Face_Back_{i}', signs / 'sign_bulletin.png', x - batch.s*0.054*metre_px,
                  ground + 1.38, z - batch.c*0.054*metre_px, 3.41, 1.55, yaw + 180, detail_col,
                  emissive=0.08, height_is_meters=True)


def _scooter(batch, paint, rubber, steel, red, white):
    # X is the axle; the front wheel and wire basket face local -Y.
    for y in (-0.55, 0.55):
        wheel = [(0, y + 0.184*math.cos(a*math.tau/16), 0.225 + 0.184*math.sin(a*math.tau/16)) for a in range(16)]
        batch.tube(rubber, wheel, 0.041, 8, closed=True)
        batch.tube(steel, [(-0.028, y, 0.225), (0.028, y, 0.225)], 0.143, 16)
        batch.tube(rubber, [(-0.033, y, 0.225), (0.033, y, 0.225)], 0.091, 10)
        arch = [(0, y + 0.271*math.cos(a*math.pi/10), 0.225 + 0.271*math.sin(a*math.pi/10)) for a in range(1, 10)]
        batch.tube(paint, arch, 0.047, 6)
    batch.box(rubber, 0, -0.06, 0.172, 0.32, 0.48, 0.11, 0.044)
    batch.box(paint, 0, 0.27, 0.41, 0.29, 0.33, 0.40, 0.063)
    batch.box(rubber, 0, 0.22, 0.65, 0.36, 0.48, 0.11, 0.082)
    batch.box(rubber, 0, 0.62, 0.62, 0.33, 0.28, 0.085, 0.053)
    batch.box(red, 0, 0.77, 0.54, 0.19, 0.046, 0.068)
    batch.tube(steel, [(0.12, 0.22, 0.32), (0.27, 0.37, 0.012)], 0.013)
    batch.tube(paint, [(0, -0.55, 0.225), (0, -0.40, 0.67), (0, -0.39, 0.92)], 0.031)
    batch.tube(rubber, [(-0.35, -0.39, 1.01), (-0.18, -0.39, 1.00), (0, -0.39, 0.92),
                        (0.18, -0.39, 1.00), (0.35, -0.39, 1.01)], 0.021)
    batch.box(white, 0, -0.443, 0.91, 0.18, 0.088, 0.096, 0.032)
    for sign in (-1, 1):
        dx = sign*0.102
        batch.tube(paint, [(dx, -0.42, 0.69), (dx, -0.36, 0.35), (dx, -0.28, 0.21),
                           (dx, 0.20, 0.21), (dx, 0.43, 0.33), (dx, 0.55, 0.225)], 0.026)
        batch.tube(steel, [(dx, 0.58, 0.23), (dx, 0.70, 0.55), (dx, 0.43, 0.59)], 0.018)
        batch.tube(steel, [(sign*0.22, -0.39, 1.01), (sign*0.29, -0.34, 1.18)], 0.009)
        batch.box(rubber, sign*0.30, -0.34, 1.18, 0.12, 0.042, 0.075, 0.018)
        batch.box(steel, sign*0.30, -0.316, 1.18, 0.10, 0.01, 0.057)
    for h, w, d in ((0.63, 0.142, 0.10), (0.71, 0.158, 0.11), (0.81, 0.175, 0.12)):
        batch.tube(rubber, [(-w, -0.58-d, h), (w, -0.58-d, h), (w, -0.58+d, h), (-w, -0.58+d, h)], 0.007, 4, closed=True)
    for dx in (-0.14, -0.07, 0, 0.07, 0.14):
        batch.tube(rubber, [(dx*1.22, -0.70, 0.81), (dx, -0.68, 0.63), (dx, -0.48, 0.63), (dx*1.22, -0.46, 0.81)], 0.005, 4)


def _kerbs_and_drains(batch, stone, steel, dark):
    scale = batch.convert(1, 0, 0).x - batch.convert(0, 0, 0).x
    # Short runs on R2 footpaths, with gaps at junctions, crossings and entrances.
    for x0, x1, z, top in ((393, 531, 678.5, 0.069), (393, 531, 697.5, 0.069),
                           (1014, 1147, 693.5, 0.072), (1014, 1147, 712.5, 0.072),
                           (846, 923, 1088.25, 0.128), (978, 1183, 1088.25, 0.128),
                           (1234, 1342, 1123.75, 0.128), (1398, 1451, 1123.75, 0.128)):
        batch.at(x0, z, top)
        length = (x1-x0)*scale
        segments = round(length / 1.5)
        span = length / segments
        for i in range(segments):
            batch.box(stone, (i + 0.5)*span, 0, -0.048, span-0.009, 0.17, 0.154)
        for i in range(2, segments, 10):
            dy = 0.215 if z in (678.5, 693.5, 1088.25) else -0.215
            cx = (i+0.5)*span
            batch.box(dark, cx, dy, 0.008, 0.67, 0.244, 0.015)
            for side in (-1, 1):
                batch.box(steel, cx, dy + side*0.118, 0.020, 0.69, 0.023, 0.016)
            for bar in range(-5, 6):
                batch.box(steel, cx+bar*0.063, dy, 0.020, 0.028, 0.223, 0.016)


def _garden_borders(batch, make_mat):
    # Irregular, clipped hedges and staggered topiary in one shared mesh.
    rng = random.Random(810)
    greens = [make_mat('Mat_Garden_%d' % i, colour, 0.94) for i, colour in enumerate(
        [(0.027, 0.086, 0.024), (0.048, 0.127, 0.038), (0.092, 0.158, 0.042)])]

    def crown(x, y, bottom, rx, ry, height):
        rings = []
        mat = rng.choice(greens)
        for z, width in ((0, 0.70), (0.38, 1), (0.81, 0.81), (0.99, 0.42)):
            ring = []
            for j in range(9):
                a = j * math.tau / 9 + z * 0.24
                r = width * rng.uniform(0.9, 1.08)
                ring.append(batch.vertex(x + rx*r*math.cos(a), y + ry*r*math.sin(a),
                                         bottom + (z + rng.uniform(-0.035, 0.035))*height))
            if rings:
                batch.bridge(mat, rings[-1], ring)
            rings.append(ring)
        batch.face(mat, *reversed(rings[0]))
        batch.face(mat, *rings[-1])

    # Leave the vehicle crossings, kerbs, benches and main doorway open.
    for z in (1065, 1147):
        for start, end in ((849, 952), (987, 1116), (1197, 1293), (1315, 1436)):
            for px in range(start, end, 6):
                batch.at(px, z, 0.02)
                crown(0, 0, 0, 1.42, 0.82, rng.uniform(0.70, 1.28))
                crown(0.5, 0.44, 0, 0.81, 0.69, rng.uniform(0.56, 0.77))
    batch.at(1517, 1106, 0.16)
    for i in range(40):
        a = i*math.tau/40
        crown(4.78*math.cos(a), 4.78*math.sin(a), 0, 0.74, 0.76, rng.uniform(0.78, 0.93))
    for px in [662, 676, 691, 706, 721, 842, 857, 872, 887, 901]:
        batch.at(px, 676, PLAZA_Y)
        crown(0, 0, 0.03, 1.37, 1.22, rng.uniform(1.54, 2.09))


def add_street_details(detail_col, px_to_blender_m, make_simple_mat, make_textured_plane, signs):
    import bpy
    bpy.context.view_layer.update()
    _remove_table_proxies(bpy.data.objects['J'], px_to_blender_m)
    _resurface_paths(bpy.data.objects['G'], px_to_blender_m, make_simple_mat)
    steel = make_simple_mat('Mat_StreetSteel', (0.38, 0.41, 0.42), 0.38, 0.64)
    dark = make_simple_mat('Mat_StreetRubber', (0.031, 0.036, 0.038), 0.76)
    red = make_simple_mat('Mat_StreetRed', (0.39, 0.035, 0.032), 0.53, 0.24)
    blue = make_simple_mat('Mat_StreetTableBlue', (0.028, 0.11, 0.32), 0.54)
    white = make_simple_mat('Mat_StreetEnamel', (0.79, 0.80, 0.75), 0.43)
    green = make_simple_mat('Mat_StreetCanopy', (0.032, 0.205, 0.14), 0.51, 0.28)
    stone = bpy.data.materials['slab']
    base = bpy.data.materials['pave']
    props = _Batch(px_to_blender_m)
    _table_tennis(props, blue, red, white)
    _stone_sets(props, stone, base)
    _stations(props, steel, dark, green, base)
    _notices(props, steel, green, dark, make_textured_plane, signs, detail_col)
    props.link('Campus_StreetDetails', detail_col)
    bikes = _Batch(px_to_blender_m)
    burgundy = make_simple_mat('Mat_StreetBurgundy', (0.32, 0.085, 0.099), 0.50, 0.13)
    for i, (x, z, yaw) in enumerate(PARKED):
        bikes.at(x, z, COURT_Y, yaw)
        _scooter(bikes, white if i % 2 else burgundy, dark, steel, red, white)
    bikes.link('Campus_StreetScooters', detail_col)
    edging = _Batch(px_to_blender_m)
    _kerbs_and_drains(edging, stone, steel, dark)
    edging.link('Campus_StreetPaving', detail_col)
    planting = _Batch(px_to_blender_m)
    _garden_borders(planting, make_simple_mat)
    planting.link('Campus_GardenBorders', detail_col)
