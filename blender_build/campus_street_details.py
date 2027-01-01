"""Photo-referenced street furniture for the existing R2 campus GLB."""
import math
import random


# Original J group table centres, measured in the rectified R2 image.
TABLES = [(407 + i * 27, 843) for i in range(7)] + [(995 + i * 25, 848) for i in range(8)]
# Separate from TABLES: only the original J proxy centres may take part in removal.
COURTYARD = ((571, 689, .0691), (592, 689, .0691), (608, 689, .0691),
             (962, 702, .0717), (978, 702, .0717), (999, 702, .0717))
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
    for x, z, ground in [*((x, z, COURT_Y) for x, z in TABLES), *COURTYARD]:
        batch.at(x, z, ground)
        batch.box(blue, 0, 0, 0.733, 1.525, 2.74, 0.054, 0.016)
        for sign in (-1, 1):
            batch.box(white, 0.747*sign, 0, 0.762, 0.018, 2.70, 0.004)
            batch.box(white, 0, 1.358*sign, 0.762, 1.492, 0.016, 0.004)
            # Outdoor tables use red uprights and triangulated cross-braces.
            for end in (-1, 1):
                a, b = .545*sign, .95*end
                batch.tube(red, [(a,b,.018),(a,b,.708)], .027, 8)
                batch.tube(red, [(a,b,.0),(a,b,.026)], .054, 8)
                batch.tube(red, [(a,b,.117),(a,.37*end,.666)], .014)
            batch.tube(red, [(.545*sign,-.95,.245),(.545*sign,.95,.245)], .016)
            batch.tube(red, [(-.545,.95*sign,.492),(.545,.95*sign,.492)], .021)
            batch.box(blue, sign*.716, 0,.69,.028,2.52,.039)
        batch.box(white, 0, 0, 0.762, 0.008, 2.70, 0.004)
        batch.box(red, 0, 0, 0.843, 1.59, 0.024, 0.158)
        batch.box(red, 0, 0, 0.93, 1.61, 0.037, 0.016)


def _granite(make_mat):
    import bpy
    import numpy as np
    mat = make_mat('Mat_StudyGranite', (.45,.44,.43), .71)
    mat['tile_m'] = .88
    rng = np.random.default_rng(519)
    field = rng.normal(0.,1.,(512,512))
    grain = .57*field + .36*np.roll(field, 1, axis=0) + .36*np.roll(field, 1, axis=1)
    flecks = np.where(grain < -.92, -.175, np.where(grain > .87, .167, 0.))
    rgba = np.ones((512,512,4),dtype='f')
    rgba[:,:,:3] = (.42 + flecks + grain*.05)[:,:,None]*(1.02,1.,.985)
    im = bpy.data.images.new('Salt and pepper stone',width=512,height=512,alpha=False)
    im.pixels.foreach_set(rgba.ravel()); im.update(); im.pack()
    nt = mat.node_tree
    tex = nt.nodes.new('ShaderNodeTexImage'); tex.image = im
    nt.links.new(tex.outputs[0],nt.nodes.get('Principled BSDF').inputs['Base Color'])
    return mat


def _stone_sets(batch, granite, base):
    for x, z in STONE_SETS:
        batch.at(x, z, PLAZA_Y)
        batch.box(granite, 0, 0, 0.745, 1.42, 0.81, 0.085, 0.025)
        for px, py in ((.09, .19), (-.08, -.19)):
            batch.tube(base, [(px, py, .7875), (px, py, .791)], .011, 8)
        for side in (-1, 1):
            batch.box(base, side*0.47, 0, 0.35, 0.17, 0.56, 0.70)
            batch.box(granite, 0, side*0.84, 0.427, 1.38, 0.37, 0.086, 0.022)
            for leg in (-0.45, 0.45):
                batch.box(base, leg, side*0.84, 0.193, 0.16, 0.29, 0.386)


def _after_class(batch, ink, red, paper, steel, green):
    # Leave the two quiet tables bare. Study materials sit on the measured stone
    # surface at the two occupied benches, clear of the seated elbows.
    for (x, z), yaw, side in zip(STONE_SETS[2:], (8, -14), (1, -1)):
        batch.at(x, z, PLAZA_Y + .7875, yaw)
        batch.box(ink, -.18, 0, .002, .338, .225, .004, .006)
        # Pages rise just above the binding. The figures are original study diagrams.
        def page(u, v, side, lift=0.0):
            return (-.18 + side*u, v, .013 + .010*math.sin(math.pi*u/.165)*math.exp(-8*u) + lift)
        for edge in (-1, 1):
            batch.box(paper, -.18 + edge*.082, 0, .008, .16, .217, .009, .004)
            for k in range(16):
                l, r = k*.01025, (k+1)*.01025
                corners = [(l,-.108),(r,-.108),(r,.108),(l,.108)]
                if edge < 0: corners.reverse()
                batch.face(paper, *(batch.vertex(*page(u,v,edge)) for u,v in corners))
            for i in range(9):
                end = .112 if i in (3,8) else .143
                batch.tube(steel,[page(.022+(end-.022)*j/10,-.026-i*.008,edge,.0006) for j in range(11)],.00056,3)
            for j, color in enumerate((green,red,steel,ink)):
                arc = [(j+k/10)*math.pi/2 for k in range(11)]
                batch.tube(color,[page(.082+.034*math.cos(a),.044+.034*math.sin(a),edge,.0026) for a in arc], .0034,5)
            batch.tube(steel,[page(.035+.009*j,.044,edge,.001) for j in range(12)], .00065,4)
        batch.tube(red,[(-.18,-.108,.014),(-.18,-.02,.015),(-.18,.102,.014)],.001)
        batch.tube(ink,[(.042,.08,.793-.7875),(.134,-.053,.0055)],.0055,8)
        batch.at(x, z, PLAZA_Y + .7875, -yaw*.38)
        for j in range(1 if side < 0 else 3):
            batch.box((red,ink,green)[j],.355+.007*j,.05-.01*j,.013+.026*j,.175,.228,.026,.006)
            batch.box(paper,.359+.007*j,.05-.01*j,.013+.026*j,.171,.229,.019,.003)
        batch.at(x, z, PLAZA_Y + .7875)
        for low, high, radius, mat in [(0,.17,.037,green),(.17,.184,.032,steel),(.184,.215,.035,ink)]:
            batch.tube(mat,[(.54,side*.17,low),(.54,side*.17,high)],radius,12)
    # A pair of paddles left at opposite ends of just one table.
    for sign in (-1,1):
        batch.at(*TABLES[8], COURT_Y + .761)
        cx,cy=.32*sign,sign*1.02
        batch.tube(ink,[(cx,cy,.009),(cx+.072*sign,cy+.164*sign,.009)],.009,8)
        batch.tube(red if sign == 1 else ink,[(cx,cy,0),(cx,cy,.018)],.078,16)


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
    _stone_sets(props, _granite(make_simple_mat), base)
    _after_class(props, dark, red, white, steel, green)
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
