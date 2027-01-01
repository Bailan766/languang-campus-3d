"""R2 K, P and T details. Run after add_real_campus_details, before UV/AO.

K's two booths replace the brick and glass boxes; their west canopy masts
now bear on the lintels. Other source meshes are read-only. Positions below
are Blender world metres, +Y north, +Z up. Pixel coordinates identify source
parts, not the dimensions of the new metalwork.
"""
from collections import defaultdict
from math import dist

from campus_street_details import _Batch


_BOOTH_FLOOR = .10
_BOOTH_HEAD = _BOOTH_FLOOR + 2.70


def _faces(obj, *finishes):
    """Read transformed corners once, including split GLB triangle vertices."""
    mesh = obj.data
    names = [m.name.split('.')[0] if m else '' for m in mesh.materials]
    points = [tuple(obj.matrix_world @ v.co) for v in mesh.vertices]
    for f in mesh.polygons:
        name = names[f.material_index]
        if not finishes or name in finishes:
            yield f.index, name, [points[i] for i in f.vertices]


def _bounds(points):
    axes = list(zip(*points))
    if not axes:
        raise ValueError('Arrival: missing reference geometry')
    return [(min(a), max(a)) for a in axes]


def _mid(pair):
    return sum(pair) * .5


def _mix(a, b, t):
    return tuple(i + (j-i)*t for i, j in zip(a, b))


def _require(ok, label):
    if not ok:
        raise ValueError('Arrival: unexpected source geometry: ' + label)


class _Parts(_Batch):
    def __init__(self, convert):
        super().__init__(convert)
        self.x = self.y = self.z = self.s = 0.0
        self.c = 1.0

    def moulding(self, mat, a, b, profile, west_gap=0):
        """Mitred section, optionally stopped and capped at the west jambs."""
        rings = []
        for offset, h in profile:
            x, y = a+offset, b+offset
            path = [(-x, -y), (x, -y), (x, y), (-x, y)]
            if west_gap:
                path = [(-x, -west_gap), *path, (-x, west_gap)]
            rings.append([self.vertex(u, v, h) for u, v in path])
        if west_gap:
            sections = list(zip(*rings))
            for start, end in zip(sections, sections[1:]):
                self.bridge(mat, end, start)
            self.face(mat, *sections[0])
            self.face(mat, *reversed(sections[-1]))
        else:
            for i, ring in enumerate(rings):
                self.bridge(mat, rings[i-1], ring)

    def collar(self, mat, point, radius, lo, hi):
        x, y, z = point
        self.tube(mat, [(x, y, z+lo), (x, y, z+hi)], radius, 10)

    def stay(self, mat, a, b, radius=.023):
        self.tube(mat, [a, b], radius)
        # Short swaged termination; the free end seats inside the anchor.
        self.tube(mat, [_mix(a, b, .008), _mix(a, b, .095)], radius*1.85)


def _booth(faces, key, block, scale, convert, mat):
    l, r, n, s = block['rect']
    cx, cy, _ = convert((l+r)/2, 0, (n+s)/2)
    east, north, _ = convert(r, 0, n)
    old, boxes = [], defaultdict(list)
    for index, finish, pts in faces:
        if finish in ('brick', 'glass') and all(abs(p[1]-cy) < north-cy+.02 for p in pts):
            old.append(index)
            boxes[finish].extend(pts)
    (west, x), (south, y), (base, h) = _bounds(boxes['brick'])
    (gx, front), (g0, g1), (lo, hi) = _bounds(boxes['glass'])
    _require(len(old) == 24 and all(len(v) == 36 for v in boxes.values()) and
             max(abs(x-east), abs(y-north), abs(west+x-2*cx), abs(south+y-2*cy),
                 abs(h-block['height']*scale), abs(gx-x), abs(g0+g1-2*cy)) < .005
             and front > x and base < lo < hi < h and south < g0 < g1 < y, key)
    a, b, w = (x-west)/2, (y-south)/2, (g1-g0)/2
    shell, trim = _Parts(convert), _Parts(convert)
    brick, stone, metal = mat['brick'], mat['terrace'], mat['Mat_DarkFrame']
    # East elevation. Looking in from the road: local X north, Y west.
    shell.at(r, (n+s)/2, 0, 90)
    trim.at(r, (n+s)/2, 0, 90)

    def loop(width, bottom, top, depth):
        return [shell.vertex(u, depth, z) for u, z in
                ((-width, bottom), (width, bottom), (width, top), (-width, top))]

    mouth = loop(w, lo, hi, 0)
    jamb = loop(w, lo, hi, .19)
    pane = loop(w-.065, lo+.065, hi-.065, .235)
    shell.bridge(brick, loop(b, base, h, 0), mouth)
    shell.bridge(stone, mouth, jamb)
    shell.bridge(metal, jamb, pane)
    shell.face(mat['glass'], *pane)
    # Return walls, closed underside; the existing warm roof closes the top.
    for u in (-b, b):
        end = [shell.vertex(u, d, z) for d, z in ((0, base), (2*a, base), (2*a, h), (0, h))]
        shell.face(brick, *(end if u > 0 else end[::-1]))
    # Campus side: x=1454, z=1050/1162 ±4 rectified pixels. The sill
    # ends flush with the interior floor; nothing spans the clear opening.
    door = convert(l, 0, (n+s)/2-4)[1] - cy
    floor, head = _BOOTH_FLOOR, _BOOTH_HEAD
    shell.bridge(brick, loop(door, floor, head, 2*a), loop(b, base, h, 2*a))
    shell.box(stone, 0, 2*a+.21, (base+floor)/2, 2*door, .42, floor-base)
    for side in (-1, 1):
        shell.box(metal, side*(door+.04), 2*a+.08, head/2, .08, .48, head)
        shell.box(stone, side*(door+.20), 2*a+.10, head/2, .24, .50, head, .025)
    shell.box(metal, 0, 2*a+.08, head+.04, 2*door+.64, .48, .08)
    shell.box(stone, 0, 2*a+.15, head+.22, 2*door+.88, .84, .28, .045)
    shell.box(metal, 0, 2*a+.54, head+.36, 2*door+.96, .14, .055, .018)
    shell.face(brick, *(shell.vertex(u, v, base) for u, v in
                        ((-b, 0), (-b, 2*a), (b, 2*a), (b, 0))))
    shell.box(stone, 0, .015, lo-.04, 2*w+.28, .46, .135, .032)
    shell.box(stone, 0, -.19, hi+.066, 2*w+.56, .55, .18, .05)
    for i in range(1, 5):
        trim.box(metal, w*(i*.4-1), .166, (lo+hi)/2, .068, .15, hi-lo-.042)
    trim.box(metal, 0, .19, hi-.53, 2*w-.05, .108, .065)
    trim.box(metal, 0, -.42, hi-.042, 2*w+.41, .032, .054)
    # Retain the side piers and west corners; the portal replaces the inner pair.
    shell.at((l+r)/2, (n+s)/2, 0)
    for side in (-1, 1):
        for u in (-a+.24, -a/3, a/3, a-.24):
            shell.box(brick, u, side*(b+.053), h/2, .38, .18, h-.08, .026)
        shell.box(brick, -a-.052, side*(b-.25), h/2, .21, .34, h-.12, .02)
        shell.box(stone, a+.048, side*(b-.26), h/2, .21, .32, h-.14, .023)
    shell.moulding(mat['dark'], a, b, [(.185, -.21), (.185, .36), (.13, .42),
                                       (-.04, .42), (-.04, -.21)], west_gap=door+.20)
    shell.moulding(stone, a, b, [(.17, h-.29), (.31, h-.12), (.31, h+.018),
                                (-.03, h+.018), (-.03, h-.29)])
    return old, [('Arch_'+key+'_Masonry', shell), ('ArchMid_'+key+'_Sash', trim)]


def _high_sails(faces, batch, convert, mat):
    """R2 upper tent fans: shared valleys have two coincident edge samples."""
    steel = mat['Mat_GateSteelTruss']
    hems, peaks = {}, set()
    for _, name, pts in faces:
        if name != 'white':
            continue
        a, b, tip = sorted(pts, key=lambda p: p[2])
        hems[tuple(sorted((a, b)))] = tip
        peaks.add(tip)
    _require(len(peaks) == 4 and len(hems) == 112, 'K tent tips and shared valleys')
    # Each side is an eight-segment catenary; sweep once, not eight capped rods.
    curves = defaultdict(set)
    for (a, b), tip in sorted(hems.items()):
        axis = 0 if abs(a[0]-b[0]) < .001 else 1
        curves[axis, a[axis], tip[1-axis]].update((a, b))
    for (axis, _, _), points in curves.items():
        _require(len(points) == 9, 'K hem samples')
        batch.tube(steel, sorted(points, key=lambda p: p[1-axis]), .064, 5)
    nodes = sorted({p for edge in hems for p in edge})
    # Existing rim posts stop short of the high membrane. Connect to its
    # actual scallop, not to the newer lower sail or the nominal roof plane.
    for px in (1446, 1489):
        for pz in (1031, 1069, 1143, 1181):
            x, y, _ = convert(px, 0, pz)
            pts = [p for _, name, vs in faces if name == 'rim' for p in vs
                   if abs(p[0]-x) < .25 and abs(p[1]-y) < .25]
            _, _, (bottom, top) = _bounds(pts)
            head = (x, y, top-.17)
            batch.collar(steel, head, .268, -.12, .09)
            batch.collar(steel, (x, y, bottom), .32, -.22, .24)
            near = min(nodes, key=lambda p: dist(head, p))
            batch.tube(steel, [head, near], .086)
    for pz in (1050, 1162):
        x, y, _ = convert(1454, 0, pz)
        top = max(p[2] for _, name, vs in faces if name == 'cream' for p in vs
                  if abs(p[0]-x) < .25 and abs(p[1]-y) < .25)
        eye = (x, y, top-.24)
        batch.collar(steel, eye, .286, -.12, .11)
        for peak in sorted(peaks):
            if abs(peak[1]-y) < 6:
                batch.collar(steel, peak, .161, -.075, .18)
                batch.stay(steel, eye, peak, .036)


def _low_sails(canopy, posts, convert, mat):
    steel = mat['Mat_GateSteelTruss']
    batch, fittings = _Parts(convert), _Parts(convert)
    # The centre arch is unindexed quad soup. Weld by position for lookup
    # only; the three sails overlap in plan, not in 3D.
    grid = defaultdict(set)
    for _, _, pts in _faces(canopy):
        for p in pts:
            grid[p].update(pts)
    sheets = []
    while grid:
        todo, sheet = [next(iter(grid))], set()
        while todo:
            p = todo.pop()
            if p not in sheet:
                sheet.add(p)
                todo.extend(grid.pop(p))
        sheets.append(sheet)
    _require(sorted(map(len, sheets)) == [63, 99, 99], 'Gate_TensileCanopy')
    middle, *wings = sorted(sheets, key=len)
    rims = []
    for sheet in [middle, *wings]:
        bounds = _bounds(sheet)
        edges = []
        for axis in (0, 1):
            for value in bounds[axis]:
                path = sorted((p for p in sheet if p[axis] == value), key=lambda p: p[1-axis])
                batch.tube(steel, path, .078)
                edges.append(path)
        rims.append(edges)
    # create_cone(..., segments=10, cap_tris=False): actual top is the
    # nominal height + 75 mm on e990063, measured here from its cap.
    caps = [pts for _, _, pts in _faces(posts) if len(pts) == 10]
    _require(len(caps) == 16, 'Gate_TrussColumns')
    for cap in caps:
        x, y, z = map(_mid, _bounds(cap))
        if z < 1:
            batch.collar(steel, (x, y, z), .34, -.26, .21)
            fittings.collar(mat['Mat_DarkFrame'], (x, y, z), .36, .135, .18)
            continue
        head = (x, y, z-.065)
        batch.collar(steel, head, .25, -.14, .145)
        edges = min(rims[1:], key=lambda e: min(dist(head, p) for path in e for p in path))
        # Fork to both adjacent hems, with a tension stay to the ridge.
        side = min(edges[:2], key=lambda path: abs(path[0][0]-x))
        end = min(edges[2:], key=lambda path: abs(path[0][1]-y))
        for path in (side, end):
            foot = min(path, key=lambda p: dist(head, p))
            batch.tube(steel, [head, foot], .085)
            fittings.collar(mat['Mat_DarkFrame'], foot, .105, -.09, .09)
        batch.stay(steel, head, max(side, key=lambda p: p[2]))
        corner = min(middle, key=lambda p: dist(head, p))
        if dist(head, corner) < 2:
            batch.tube(steel, [head, corner], .074)
    return [('Arch_K_LowerTruss', batch), ('ArchNear_K_Sockets', fittings)]


def _plaza(plaza, main, convert, mat):
    podium, rig = _Parts(convert), _Parts(convert)
    x, y, _ = convert(782, 0, 769)
    faces = list(_faces(plaza, 'dark', 'rim', 'terrace'))
    (l, r), (s, n), (base, top) = _bounds(p for _, name, pts in faces if name == 'dark'
                                          for p in pts if abs(p[1]-y) < 4)
    pole = [p for _, name, pts in faces if name == 'rim' for p in pts]
    (u, v), _, (_, tip) = _bounds(pole)
    _require(abs(_mid((l, r))-x)+abs(_mid((s, n))-y)+abs(_mid((u, v))-x) < .01 and
             any(abs(p[2]-base) < .002 for _, m, pts in faces if m == 'terrace' for p in pts), 'P flag')
    stone, steel = mat['terrace'], mat['Mat_GateSteelTruss']
    a, b = (r-l)/2, (n-s)/2
    podium.at(782, 769, 0)
    podium.moulding(stone, a, b, [(.105, base-.02), (.105, base+.10), (.055, base+.15),
                                 (-.04, base+.15), (-.04, base-.02)])
    podium.box(stone, 0, 0, top-.018, 2*a+.15, 2*b+.15, .12, .065)
    podium.collar(mat['dark'], (0, 0, top), .47, .025, .18)
    podium.collar(steel, (0, 0, top), .266, .16, .38)
    rig.collar(steel, (x, y, tip), .17, -.19, -.06)
    rig.collar(steel, (x, y, top), .16, 1.06, 1.14)
    # Keep the halyard on the west side, clear of the existing flag face.
    rig.tube(steel, [(u, y, top+1.1), (u-.085, y, top+1.19),
                     (u-.085, y, tip-.25), (u, y, tip-.13)], .011, 4)
    # The six original ash tops widen *towards* the building. Read only the
    # outer corners; the lobby bisect can split each triangle many times.
    levels = defaultdict(list)
    for _, _, pts in _faces(main, 'ash'):
        z = pts[0][2]
        if .14 < z < 1.3 and all(abs(p[2]-z) < .001 for p in pts):
            levels[round(z, 4)].extend(pts)
    steps = [_bounds(pts) for _, pts in sorted(levels.items())]
    _require(len(steps) == 6 and all(a0[1][0] < a1[1][0] and a0[0][0] > a1[0][0]
                                     for a0, a1 in zip(steps, steps[1:])), 'A stair sides')
    trim = _Parts(convert)
    for i, ((left, right), (front, back), (_, h)) in enumerate(steps):
        stop = steps[i+1][1][0] if i+1 < len(steps) else min(back, convert(0, 0, 670)[1])
        run = stop-front
        _require(run > .2 and h > base, 'stair run')
        for sign, edge in ((-1, left), (1, right)):
            centre = edge+sign*.07
            trim.box(mat['dark'], centre, front+run/2, (base+h)/2, .19, run+.03, h-base+.045, .014)
            trim.box(stone, centre, front+run/2, h+.029, .244, run+.062, .074, .023)
            # Short return across the exposed end of the riser, never across the walk.
            trim.box(stone, edge-sign*.20, front-.014, h-.018, .43, .075, .053, .01)
    return [('Arch_P_Plinth', podium), ('ArchMid_P_Halyard', rig), ('Arch_P_StepEnds', trim)]


def _goal(convert, steel, net, name, posts, rear, ground, direction):
    frame, mesh = _Parts(convert), _Parts(convert)
    (l, r), (s, n), heights = _bounds(posts)
    # Post extrema include the radii. Recover each axis from its own ring.
    l, r = [_mid(_bounds(p for p in posts if abs(p[0]-end) < .35)[0]) for end in (l, r)]
    y = (s+n)/2
    z = _mid(heights)
    _require(7 < r-l < 8 and 2.3 < z-ground < 2.9, name)
    if rear:
        _, yr, heights = _bounds(rear)
        back, high = _mid(yr), _mid(heights)
        _require(1 < (back-y)*direction < 1.6, name+' back')
        shoulder = back
    else:
        # The R2 pitch has a front frame only. A shallow return and a sloped
        # net keep the back open structurally; no second goal is placed here.
        back, shoulder, high = y+direction*1.36, y+direction*.61, z-.11
    bottom = ground+.034
    for x in (l, r):
        frame.tube(steel, [(x, y, bottom), (x, back, bottom)], .042)
        frame.tube(steel, [(x, y, z), (x, shoulder, high)], .043)
        if not rear:
            frame.tube(steel, [(x, shoulder, high), (x, back, bottom)], .031)
    frame.tube(steel, [(l, back, bottom), (r, back, bottom)], .037)
    if not rear:
        frame.tube(steel, [(l, shoulder, high), (r, shoulder, high)], .03)
    # Continuous triangular cords (no alpha cards). A single midpoint under
    # tension gives the roof of the net a slight sag; leave the mouth clear.
    for i in range(1, 37):
        x = l+(r-l)*i/37
        mesh.tube(net, [(x, y, z), (x, (y+shoulder)/2, (z+high)/2-.045),
                        (x, shoulder, high), (x, back, bottom)], .009, 3)
    for i in range(1, 12):
        t = i/12
        depth, h = shoulder+(back-shoulder)*t, high+(bottom-high)*t
        mesh.tube(net, [(l, y, z+(bottom-z)*t), (l, depth, h), (r, depth, h),
                        (r, y, z+(bottom-z)*t)], .009, 3)
    for i in range(1, 6):
        t = i/6
        d = y+(shoulder-y)*t
        h = z+(high-z)*t-.09*min(t, 1-t)
        mesh.tube(net, [(l, y+(back-y)*t, bottom), (l, d, h),
                        (r, d, h), (r, y+(back-y)*t, bottom)], .009, 3)
    return [('Arch_T_'+name, frame), ('ArchMid_T_'+name+'Net', mesh)]


def _sports(track, precision, convert, mat):
    track_faces = list(_faces(track, 'track', 'pitch', 'stripe', 'white'))
    props = list(_faces(precision, 'Mat_GoalSteel', 'Mat_BleacherBlue', 'Mat_ConcreteV5'))
    steel, net = mat['Mat_GoalSteel'], mat['Mat_StreetEnamel']
    out = []
    for end, direction, line, outer in [('North', 1, 294, 226), ('South', -1, 586, 654)]:
        # Both sets actually exist: the R2 painted pitch goals and the HQ
        # twin-frame goals on the track. Do not register one to the other.
        for pz, is_hq in ((line, False), (outer, True)):
            cx, cy, _ = convert(1353, 0, pz)
            src, finish = (props, 'Mat_GoalSteel') if is_hq else (track_faces, 'white')
            points = [p for _, m, pts in src if m == finish for p in pts
                      if abs(p[0]-cx) < 4.2 and p[2] > 2]
            front = [p for p in points if abs(p[1]-cy) < .2]
            rear = [p for p in points if abs(p[1]-cy-direction*1.28) < .2] if is_hq else []
            _require(front and (not is_hq or rear), end+' goal')
            floor = max(p[2] for _, m, pts in track_faces if m in ('track', 'pitch', 'stripe')
                        and min(q[1] for q in pts) <= cy <= max(q[1] for q in pts) for p in pts)
            out += _goal(convert, steel, net, end+('Outer' if is_hq else 'Pitch'),
                         front, rear, floor, direction)
    # Five independent long slabs, not a solid stair. Read the actual top
    # rectangles so the steel rake bears against every underside.
    rows = defaultdict(list)
    for _, m, pts in props:
        (l, r), (s, n), z = _bounds(pts)
        if n-s > 50 and r-l > .5 and z[1]-z[0] < .001:
            rows[m].append((l, r, s, n, z[0]))
    slabs = sorted(rows['Mat_ConcreteV5'], key=lambda t: t[-1])
    seats = sorted(rows['Mat_BleacherBlue'], key=lambda t: t[-1])
    _require(len(slabs) == len(seats) == 10, 'T bleachers')
    supports, rail = _Parts(convert), _Parts(convert)
    dark = mat['Mat_DarkFrame']
    _, _, south, north, _ = slabs[0]
    rear = slabs[-1][0]+.065
    guard = seats[-1][-1]+1.0
    stations = [south+.14+(north-south-.28)*i/24 for i in range(25)]
    _require(all(abs(_mid(row[:2])-_mid(seat[:2])) < .01 and
                 row[2] < seat[2] < seat[3] < row[3] and abs(row[4]-seat[4]) < .03
                 for row, seat in zip(slabs[1::2], seats[::2])), 'T bench alignment')
    for i, y in enumerate(stations):
        if i % 2 == 0:
            for l, r, _, _, bottom in slabs[::2]:
                supports.box(dark, (l+r)/2, y, (bottom-.2)/2, .18, .19, bottom+.24)
                supports.box(dark, (l+r)/2, y, bottom-.058, r-l-.06, .24, .15)
            # Tie the five bearers together below the stepped soffit.
            supports.tube(dark, [(_mid(row[:2]), y, row[4]-.28)
                                 for row in (slabs[2], slabs[-2])], .095, 4)
        rail.tube(steel, [(rear, y, slabs[-1][-1]-.06), (rear, y, guard)], .036)
    for h in (guard, guard-.43, guard-.78):
        rail.tube(steel, [(rear, stations[0], h), (rear, stations[-1], h)], .034)
    for y in (stations[0], stations[-1]):
        line = []
        for l, r, _, _, top in slabs[1::2]:
            x = (l+r)/2
            rail.tube(steel, [(x, y, top-.06), (x, y, top+.88)], .033)
            line.append((x, y, top+.88))
        rail.tube(steel, line+[(rear, y, guard)], .042)
    # Blue bench fronts turn down over the grey slabs. Put a rolled lip
    # under each edge and regularly spaced fixing clips, not a second top.
    for _, x, s, n, h in seats[1::2]:
        supports.box(dark, x-.02, (s+n)/2, h-.116, .085, n-s+.012, .075, .012)
        for y in stations[1:-1]:
            rail.box(steel, x+.007, y, h-.078, .062, .047, .173)
    return out + [('Arch_T_Rakes', supports), ('ArchMid_T_Guards', rail)]


def populate(collection, layout, convert, make_mat):
    """Use existing campus finishes. Validate all anchors before editing K."""
    import bpy
    import bmesh
    bpy.context.view_layer.update()
    objects, mat = bpy.context.scene.objects, bpy.data.materials
    gate = objects['K']
    faces = list(_faces(gate, 'brick', 'glass', 'rim', 'white', 'cream'))
    remove, parts = [], []
    for key in ('K1', 'K2'):
        old, batches = _booth(faces, key, layout['blocks'][key], layout['uniformScale'], convert, mat)
        remove.extend(old)
        parts.extend(batches)
    high = _Parts(convert)
    _high_sails(faces, high, convert, mat)
    parts.append(('Arch_K_UpperRig', high))
    parts += _low_sails(objects['Gate_TensileCanopy'], objects['Gate_TrussColumns'], convert, mat)
    parts += _plaza(objects['P'], objects['A'], convert, mat)
    parts += _sports(objects['T'], objects['Campus_SportsPrecision'], convert, mat)
    _require(len(set(remove)) == 48 and not any(name in objects for name, _ in parts), 'K replacement')
    bm = bmesh.new()
    try:
        bm.from_mesh(gate.data)
        bm.faces.ensure_lookup_table()
        # The original cream masts stand exactly in the doorway centres.
        # Raise only their bottom rings and caps; keep the sail anchors fixed.
        world = gate.matrix_world
        local = world.inverted()
        for pz in (1050, 1162):
            x, y, _ = convert(1454, 0, pz)
            foot = {v for i, finish, pts in faces if finish == 'cream' and
                    all(abs(u-x) < .25 and abs(v-y) < .25 for u, v, _ in pts)
                    for v in bm.faces[i].verts if abs((world @ v.co).z) < .005}
            _require(foot, f'K mast base {pz}')
            for vertex in foot:
                point = world @ vertex.co
                point.z = _BOOTH_HEAD+.22
                vertex.co = local @ point
        bmesh.ops.delete(bm, geom=[bm.faces[i] for i in remove], context='FACES')
        bm.to_mesh(gate.data)
    finally:
        bm.free()
    gate.data.update()
    for name, batch in parts:
        batch.link(name, collection)
