"""R2 F/R/H replacement envelopes, before metric UVs and vertex AO.

See lab/campus.py:53-79,129-143,216. Plan datums are rectified pixels;
only R2's raw elevations take uniformScale. In a facade frame X runs to
viewer's right, Y into the building, Z up. All local dimensions are metres.
The detailing is interpretive; no new buildings, interiors or uses inferred.
"""
import math

from campus_street_details import _Batch


# Rectified plan X, not a nearest-bay snap. The vaults face north.
_ENTRY_X = {'F': 492, 'FW': 428, 'FE': 577, 'S': 496, 'H1': 1042, 'H2': 1107}
_CLEAR = 2.64  # metres above the finished walking surface


class _Part(_Batch):
    def __init__(self, convert, palette):
        super().__init__(convert)
        self.palette = palette

    def face(self, finish, *indices):
        super().face(self.palette[finish], *indices)

    def rect(self, left, right, bottom, top, depth=0):
        # CCW facing the street (-Y), also the winding for a reveal's mouth.
        return [self.vertex(x, depth, h) for x, h in
                ((left, bottom), (right, bottom), (right, top), (left, top))]

    def wall(self, finish, left, right, height):
        self.face(finish, *self.rect(left, right, 0, height))

    def light(self, finish, cell, opening, pane='glass', inset=.19):
        """Four spandrel/jamb faces around a real void, returns and recessed sash."""
        a, b, lo, hi = opening
        if not (cell[0] < a < b < cell[1] and cell[2] < lo < hi < cell[3]):
            raise ValueError(f'Opening {opening} outside wall bay {cell}')
        outer = self.rect(*cell)
        mouth = self.rect(*opening)
        back = self.rect(*opening, inset - .035)
        sash = self.rect(a+.055, b-.055, lo+.055, hi-.055, inset)
        self.bridge(finish, outer, mouth)
        self.bridge(finish, mouth, back)
        self.bridge('metal', back, sash)
        self.face(pane, *sash)

    def sweep(self, finish, stations):
        """Continuous closed section, no doubled caps at intermediate stations."""
        prev = None
        for ring in stations:
            current = [self.vertex(*p) for p in ring]
            if prev is None:
                self.face(finish, *reversed(current))
            else:
                self.bridge(finish, prev, current)
            prev = current
        self.face(finish, *prev)


def _at(parts, x, z, angle=0):
    for part in parts:
        part.at(x, z, 0, angle)


def _portal(core, trim, finish, left, right, top, x, p, floor, accent, arcade=0):
    """Replace a ground-floor wall span. Only the lintel spans the clear path.
    Core is at the wall, trim at the outer column line for recessed arcades.
    """
    half = 4*p
    head = floor+_CLEAR
    if not left < x-half < x+half < right or head+.24 >= top:
        raise ValueError(f'Portal at {x} does not fit span {left}..{right}')
    core.face(finish, *core.rect(x-half, x+half, head, top))
    for a, b in ((left, x-half), (x+half, right)):
        if finish == 'brick' or b-a <= .95:
            core.wall(finish, a, b, top)
        else:
            # Fixed sidelights, independent of the original door hardware.
            lo, hi = floor+.58, head+.18
            core.light(finish, (a, b, 0, top), (a+.26, b-.26, lo, hi))
            trim.box('cream', (a+b)/2, arcade+.015, lo, b-a-.40, .31, .085)

    width = 2*half+.32
    tip = .46 if arcade else .84
    core.box('cream', x, -.055, head+.12, width, .31, .24)
    trim.box(accent, x, arcade-.221, head+.12, width+.06, .046, .15)
    for sign in (-1, 1):
        u = x+sign*(half+.08)
        core.box('cream', u, -.055, head/2, .16, .31, head)
        trim.box(accent, u, arcade-.221, head/2, .075, .046, head)
        # Knee braces are outboard of the jamb edges, including the tube radius.
        trim.tube('metal', [(u, arcade-.22, head-.45), (u, arcade-tip, head+.17)], .035)
    trim.box(accent, x, arcade-(tip+.07)/2, head+.22, width+.26, tip+.15, .10)


def _windows(core, trim, finish, width, height, centres, half, floors, sill, head,
             pane='glass', top=None, entrance=None):
    # Partition even the partial bays (FW's north return) without a backing wall.
    cuts = [0] + [(a+b)/2 for a, b in zip(centres, centres[1:])] + [width]
    if entrance:
        # FW straddles a bay seam; FE is offset within one bay.
        centre, p = entrance
        left = max(c for c in cuts if c < centre-4*p)
        right = min(c for c in cuts if c > centre+4*p)
        _portal(core, trim, finish, left, right, height/floors, centre, p, .10, 'wine')
    for i in range(floors):
        base = height*i/floors
        for x, a, b in zip(centres, cuts, cuts[1:]):
            if not i and entrance and a >= left and b <= right:
                continue
            lo, hi = base+sill, base+head
            end = top if top is not None and i+1 == floors else height*(i+1)/floors
            core.light(finish, (a, b, base, end),
                       (x-half, x+half, lo, hi), pane)
            trim.box('cream', x, .025, lo-.016, 2*half+.14, .31, .085)
            trim.box('cream', x, .147, (lo+hi)/2, .055, .102, hi-lo-.06)
            if half > .95:
                trim.box('cream', x, .14, hi-.44, 2*half-.08, .09, .05)


def _row(core, trim, finish, width, height, margin, count, floors, scale, pane='glass', entrance=None):
    pitch = (width-2*margin)/count
    _windows(core, trim, finish, width, height, [margin+(j+.5)*pitch for j in range(count)],
             .36*pitch, floors, (.54*height/floors)-.78*scale, (.54*height/floors)+.78*scale,
             pane, entrance=entrance)


def _flat_roof(core, outline, height, scale):
    """One stepped deck and mitred parapet, including the FW north infill.
    Outline follows the exposed perimeter CCW in Blender XY, not image XY.
    """
    def ring(offset, z):
        result = []
        for i, (x, y) in enumerate(outline):
            a, b = outline[i-1], outline[(i+1) % len(outline)]
            # Orthogonal edges: sum the two outward normals at the corner.
            dx = offset*math.copysign(1, b[1]-a[1])
            dy = offset*math.copysign(1, a[0]-b[0])
            result.append(core.vertex(x+dx, y+dy, z))
        return result

    bottom = ring(.18, height)
    lip = ring(.18, height+.18*scale)
    cap = ring(.12, height+.49*scale)
    inside = ring(-.12, height+.49*scale)
    deck = ring(-.12, height+.18*scale)
    core.face('cream', *reversed(bottom))
    core.bridge('cream', bottom, lip)
    core.bridge('rim', lip, cap)
    core.bridge('cream', cap, inside)
    core.bridge('rim', inside, deck)
    core.face('roof', *deck)


def _ends(core, trim, finish, depth, height, centre, half, sill, head, divisions):
    _windows(core, trim, finish, depth, height, [centre], half, 3, sill, head)
    # Keep the single surveyed stack of end windows. Break the blind wall
    # into structural fields instead of inventing more rooms behind it.
    core.box(finish, depth/2, -.045, .27, depth-.02, .14, .54)
    for j in range(1, divisions):
        x = depth*j/divisions
        if abs(x-centre) > half+.36:
            core.box(finish, x, -.075, height/2, .36, .22, height-.04)
    for i in (1, 2, 3):
        trim.box('cream', depth/2, -.055, i*height/3-.20, depth-.06, .19, .105)
    for sign in (-1, 1):
        core.box(finish, centre+sign*(half+.22), -.095, height/2, .28, .25, height-.03)


def _wings(core, part, blocks, p, s, collection):
    # FW is not a rectangle at its north end: the original extra 428..453
    # infill hides the eastern two rear windows. FE shares its west wall with F.
    main = blocks['F']['rect']
    for key, bays, side in [('FW', 4, -1), ('FE', 3, 1)]:
        left, right, back, front = blocks[key]['rect']
        h = blocks[key]['height']*s
        w, d = (right-left)*p, (front-back)*p
        trim = part()
        _at((core, trim), left, front)
        _row(core, trim, 'warm', w, h, 3*p, bays, 3, s, entrance=((_ENTRY_X[key]-left)*p, p))
        for z in (h/3, 2*h/3, h):
            core.box('cream', w/2, -.09, z-.22, w-.04, .25, .14)
        for x in (.27, w-.27):
            core.box('warm', x, -.10, h/2, .45, .31, h-.05, .045)
        if side < 0:
            notch = (left+right)/2
            _at((core, trim), notch, back, 180)
            pitch = (w-6*p)/bays
            _windows(core, trim, 'warm', w/2, h, [w/2-3*p-j*pitch for j in (1.5, .5)],
                     .36*pitch, 3, (.54*h/3)-.78*s, (.54*h/3)+.78*s, 'dark')
            core.at(notch, main[2], 0, -90)
            core.wall('warm', 0, (back-main[2])*p, h)
            core.at(right, main[2], 0, 180)
            core.wall('warm', 0, w/2, h)
            _at((core, trim), left, back, -90)
        else:
            _at((core, trim), right, back, 180)
            _row(core, trim, 'warm', w, h, 3*p, bays, 3, s, 'dark')
            _at((core, trim), right, front, 90)
        _ends(core, trim, 'warm', d, h, d/2, 2.1*p, 1.2*s, 2.7*s, 7)
        # Exposed courtyard returns run up to the recessed inner facade.
        start = main[3]-7.4
        core.at(right if side < 0 else left, front if side < 0 else start, 0, -side*90)
        run = (front-start)*p
        core.wall('warm', 0, run, h)
        for i in (1, 2, 3):
            core.box('cream', run/2, -.063, i*h/3-.215, run-.05, .21, .115)
        trim.link('ArchMid_'+key+'_Windows', collection)


def _arcade(core, frame, mid, near, finish, first, last, count, w, h, p, s, dining, entrance):
    """Beam-and-column arcade. The R2 full-depth transverse fins are gone."""
    pitch = (w-2*p)/count
    depth = 7.4*p
    axes = [p+j*pitch for j in range(count+1)]
    pad = .90*s if dining else .10
    # F's raised landing needs more headroom under the entire canopy and ties.
    lift = .50 if dining else 0
    visor = 3.02*s+lift
    accent = 'wine' if dining else 'aqua'
    post = .56 if dining else .48
    for j in range(first, last+int(last == count)):
        x = axes[j]
        frame.box(finish, x, .23, h/2, post, .57, h-.01, .042)
        frame.box('cream', x, .23, pad+.14, post+.10, .67, .32, .055)
        # Load path from projecting aqua visor to the pier, above the walk.
        mid.tube('metal', [(x, -.02, 3.86*s+lift), (x, -2.04*p, 3.17*s+lift)], .032)
        mid.box('metal', x, -p, 3.0*s+lift, .095, 2.38*p, .095)
        for i in (1, 2, 3):
            z = i*h/3
            frame.box(finish, x, depth/2, z-.24, post-.07, depth+.08, .56)
            if dining:
                # Flared haunch at each long-span beam seat.
                frame.sweep('cream', [[(max(.035, x-half), y, level), (min(w-.035, x+half), y, level),
                                       (min(w-.035, x+half), .53, level), (max(.035, x-half), .53, level)]
                                      for half, y, level in ((.25, -.04, z-.83), (.81, -.14, z-.29))])

    for j in range(first, last):
        x = (axes[j]+axes[j+1])/2
        a, b = (0 if j == 0 else axes[j]), (w if j+1 == count else axes[j+1])
        clear = pitch-post
        for i in range(3):
            bottom, top = i*h/3, (i+1)*h/3
            walk = bottom+.22*s if i else pad
            if not i and a <= entrance < b:
                _portal(core, mid, finish, a, b, top, entrance, p, pad, accent, depth)
                mid.box(accent, entrance, -2.3*p-.065, visor+.10*s, 8*p+.58, .04, .15)
                continue
            entry = i == 0 and (dining or j in (count//2-1, count//2))
            lo, hi = walk+(.045 if entry else .57), top-.59*s
            half = pitch/2-(.48 if dining else .39)
            # The wall frame has its own datum 7.4 px behind the columns.
            core.light(finish, (a, b, bottom, top), (x-half, x+half, lo, hi), 'glass', .22)
            divisions = 6 if dining else 4
            for k in range(1, divisions):
                u = x+half*(2*k/divisions-1)
                mid.box('metal', u, depth+.166, (lo+hi)/2, .075, .118, hi-lo-.06)
            mid.box('metal', x, depth+.15, hi-.46, 2*half-.065, .10, .074)
            if entry:
                for sign in (-1, 1):
                    u = x+sign*.13
                    pull = [(.23, .89), (.23, .93), (.135, .93), (.135, 1.37),
                            (.23, 1.37), (.23, 1.41), (.095, 1.41), (.095, .89)]
                    near.sweep('cream', [[(v, depth+y, walk+z) for y, z in pull]
                                         for v in (u-.018, u+.018)])
                mid.box('metal', x, depth+.168, walk+.175, 4*half/divisions, .124, .19)
            if not i:
                continue
            # Masonry upstand, coping and an open slot under a continuous handrail.
            frame.box(finish, x, .145, walk+.315, clear+.055, .225, .67)
            frame.box('cream', x, .136, walk+.68, clear+.038, .295, .085)
            mid.box('metal', x, .136, walk+1.035, clear+.062, .06, .065)
            for k in range(1, divisions):
                mid.box('metal', x+clear*(k/divisions-.5), .136, walk+.87, .041, .041, .34)

    a = 0 if first == 0 else axes[first]
    b = w if last == count else axes[last]
    # One section through the downstand, drip, slab and soffit. End caps
    # only where exposed (R): F terminates against the two courtyard walls.
    def run(profile, finishes):
        rings = [[frame.vertex(u, y, z) for y, z in profile] for u in (a, b)]
        for k, mat in enumerate(finishes):
            frame.face(mat, rings[0][k-1], rings[0][k], rings[1][k], rings[1][k-1])
        if not dining and first == 0:
            frame.face(finishes[0], *reversed(rings[0]))
        if not dining and last == count:
            frame.face(finishes[0], *rings[1])

    # Return slightly inside R's end walls; no cap coincident with masonry.
    if not dining:
        a += .07 if first == 0 else 0
        b -= .07 if last == count else 0
    run([(0, -.015), (depth+.025, -.015), (depth+.025, pad), (0, pad)], ['cream']*4)
    for i in (1, 2, 3):
        z = i*h/3
        lo = z-.32*s
        profile = [(-.116, lo), (1.2*p, lo), (1.2*p, z+.015)]
        finishes = ['cream', 'cream', finish]
        if i < 3:
            profile.extend([(depth+.035, z+.015), (depth+.035, z+.22*s),
                            (-.135, z+.22*s), (-.135, z+.015)])
            finishes.extend(['cream']*4)
        profile.extend([(-.035, z+.015), (-.035, lo+.067), (-.116, lo+.067)])
        run(profile, finishes+[finish]*3)
    tip, lo, hi = -2.3*p, visor, visor+.20*s
    run([(tip-.055, lo-.025), (tip+.035, lo-.025), (tip+.035, lo), (.105, lo),
         (.105, hi), (tip+.035, hi), (tip+.035, hi+.025), (tip-.055, hi+.025)],
        ['cream']*3+['aqua']*3+['cream']*2)
    near.box('cream', (a+b)/2, -2.12*p, visor-.027, b-a-.024, .042, .067)


def _steps(frame, near, w, p, s):
    # Match Godot _analytic_ground: 5 treads, wider toward the building.
    # Close the risers and cheeks instead of overlapping five floating pads.
    last = None
    for j in range(5):
        a, b = max(0, 3-2*j)*p, min(w, (102+2*j)*p)
        y, end = (3*j-21)*p, (3*j-18)*p if j < 4 else 0
        z = (.22+.17*j)*s
        lo = 0 if last is None else last[2]
        frame.face('ash', *frame.rect(a, b, lo, z, y))
        if last:
            for l, r in ((a, last[0]), (last[1], b)):
                if r > l:
                    frame.face('ash', *frame.rect(l, r, 0, lo, y))
        for x, start, stop in ((a, end, y), (b, y, end)):
            # Omit party faces buried against FW and FE.
            if x == 0 or x == w:
                continue
            frame.face('ash', frame.vertex(x, start, 0), frame.vertex(x, stop, 0),
                       frame.vertex(x, stop, z), frame.vertex(x, start, z))
        frame.face('ash', frame.vertex(a, y, z), frame.vertex(b, y, z),
                   frame.vertex(b, end, z), frame.vertex(a, end, z))
        near.box('cream', (a+b)/2, y+.005, z-.027, b-a-.025, .058, .039)
        last = a, b, z


def _signs(core, trims, w, h, p, s, dining):
    # Keep the actual R2 wine glyphs / ten rim emblems, not replacement text.
    if dining:
        for x in (p, w/2-p, w-p):
            core.box('brick', x, 1.5*p, h+1.25*s, 2*p, 3*p, 2.3*s)
        core.box('brick', w/2, 1.45*p, 15.55*s, w+.08, 3.26*p, .30*s)
        core.box('cream', w/2, -.047, 14.56*s, 42*p, .138, 1.76*s)
        for z in (13.68, 15.44):
            trims[0].box('metal', w/2, -.041, z*s, 42*p+.11, .16, .06)
    else:
        core.box('slate', w/2, 1.80*p, 13.32*s, w-6*p, 2*p, 1.84*s)
        for z in (12.46, 14.24):
            core.box('cream', w/2, 1.86*p, z*s, w-5.65*p, 2.45*p, .115)
        for j in range(10):
            x = (14+j*21)*p
            trims[j//5].tube('metal', [(x, 2.72*p, 13.98*s), (x, 7.1*p, h+.15*s)], .063)


def _school(core, part, blocks, p, s, collection, dining):
    key, count, finish = ('F', 4, 'warm') if dining else ('S', 12, 'wine')
    block = blocks[key]
    l, r, back, front = block['rect']
    w, d, h = (r-l)*p, (front-back)*p, block['height']*s
    trims = [part()] if dining else [part(), part()]
    # Rear elevation runs east-to-west; keep its original pitch at the cut.
    pitch = (w-2*p)/(count*2)
    for i, trim in enumerate(reversed(trims)):
        n = count*2//len(trims)
        start = i*w/len(trims)
        _at((core, trim), r-start/p, back, 180)
        centres = [p+(i*n+j+.5)*pitch-start for j in range(n)]
        _windows(core, trim, finish, w/len(trims), h, centres, .36*pitch, 3,
                 .54*h/3-.78*s, .54*h/3+.78*s, 'dark')
    if dining:
        _wings(core, part, blocks, p, s, collection)
        west, east = blocks['FW']['rect'], blocks['FE']['rect']
        x0, x1 = (west[0]-l)*p, (east[1]-l)*p
        y0, y1 = (front-west[3])*p, (front-east[3])*p
        notch = (front-west[2])*p
        outline = [(x0, y0), (0, y0), (0, 0), (w, 0), (w, y1), (x1, y1),
                   (x1, d), (x0/2, d), (x0/2, notch), (x0, notch)]
    else:
        outline = [(0, 0), (w, 0), (w, d), (0, d)]
        for trim, x, z, angle, centre in ((trims[0], l, back, -90, 9*p),
                                          (trims[1], r, front, 90, d-9*p)):
            _at((core, trim), x, z, angle)
            _ends(core, trim, finish, d, h, centre, 3*p, 1.35*s, 2.84*s, 3)
            # Deep red end returns, closing the corridor at the two outer piers only.
            outer, inner = (0, 7.4*p) if angle == 90 else (d-7.4*p, d)
            core.face(finish, *reversed(core.rect(outer, inner, 0, h, .32)))
            core.box(finish, 0 if angle == 90 else d, .21, h/2, .41, .44, h-.025, .04)
    _at([core, *trims], l, front)
    _flat_roof(core, outline, h, s)
    _signs(core, trims, w, h, p, s, dining)
    zone = block['group']
    for i, trim in enumerate(trims, 1):
        trim.link(f'ArchMid_{zone}_Returns_{i}', collection)
    core.at(l, front-7.4, 0)
    for start in range(0, count, 6):
        frame, mid, near = part(), part(), part()
        _at((frame, mid, near), l, front)
        _arcade(core, frame, mid, near, finish, start, min(start+6, count), count, w, h, p, s,
                dining, (_ENTRY_X[key]-l)*p)
        if dining:
            _steps(frame, near, w, p, s)
        suffix = f'_{zone}_Arcade_{start//6+1}'
        frame.link('Arch'+suffix, collection)
        mid.link('ArchMid'+suffix, collection)
        near.link('ArchNear'+suffix, collection)


def _vault(core, part, key, block, p, s, collection):
    l, r, back, front = block['rect']
    w, d = (r-l)*p, (front-back)*p
    spring, rise = 8.02*s, (block['height']-8.02)*s
    wall = 8*s
    joint = wall-.15  # gable/brick joint behind the tie beam
    frame, mid = part(), part()
    _at((core, frame, mid), l, front)
    pitch = (w-2*p)/5
    _windows(core, mid, 'brick', w, wall, [p+(j+.5)*pitch for j in range(5)],
             .36*pitch, 2, (2.16-.78)*s, (2.16+.78)*s, top=joint)
    # Same sixteen chords and four bearing stations as R2, not a circular barrel.
    curve = [(w*j/16, spring+rise*math.sin(math.pi*j/16)) for j in range(17)]
    bearings = [0, (front-555)*p, (front-522)*p, d]

    def arch(batch, mat, y0, y1, low, high, overhang=0):
        # YZ section has +X normal. Offset end caps within the gutter.
        path = [(-overhang, spring), *curve[1:-1], (w+overhang, spring)]
        batch.sweep(mat, [[(x, y0, z+low), (x, y1, z+low),
                            (x, y1, z+high), (x, y0, z+high)] for x, z in path])

    arch(core, 'azure', -.38, d+.38, -.135, 0, .045)
    for y in bearings:
        arch(frame, 'cream', y-.098, y+.098, -.055, .105, .07)
    for y, sign in ((0, -1), (d, 1)):
        if y:
            # Rotate both batches: local +Y goes south, local +X goes west.
            _at((core, mid), r, back, 180)
            _portal(core, mid, 'brick', 0, w, joint, (r-_ENTRY_X[key])*p, p, .10, 'azure')
            _at((core, mid), l, front)
        # R2 used the same fan winding at both ends. Reverse the north gable.
        # Bury the small spring transition behind the horizontal tie beam.
        for (a, za), (b, zb) in zip(curve, curve[1:]):
            panel = [core.vertex(a, y, joint), core.vertex(b, y, joint),
                     core.vertex(b, y, zb-.135), core.vertex(a, y, za-.135)]
            core.face('peach', *(panel if sign < 0 else reversed(panel)))
        edge = y+sign*.38
        arch(frame, 'cream', edge-.062, edge+.062, -.29, .04, .16)
        frame.box('cream', w/2, y+sign*.124, wall-.12, w+.47, .37, .38)
        for j in range(2, 16, 2):
            x, top = curve[j]
            mid.box('metal', x, y+sign*.14, (wall+top-.13)/2, .109, .145, top-.06-wall)
            if j in (4, 6, 10, 12):
                u = curve[j+(-2 if j < 8 else 2)][0]
                mid.tube('metal', [(u, y+sign*.155, wall), (x, y+sign*.155, top-.2)], .055)

    for x, sign in ((0, -1), (w, 1)):
        face = [core.vertex(x, 0, 0), core.vertex(x, d, 0),
                core.vertex(x, d, wall), core.vertex(x, 0, wall)]
        core.face('brick', *(face if sign > 0 else reversed(face)))
        # Keep the 5 px separation between halls free of freestanding supports.
        frame.box('brick', x+sign*.054, d/2, .31, .15, d-.04, .66)
        frame.box('cream', x+sign*.094, d/2, wall-.245, .27, d+.52, .43)
        # Folded open gutter: inner flange laps the edge of the blue sheet.
        section = [(.016, -.155), (.337, -.155), (.337, .04), (.302, .04),
                   (.302, -.118), (.055, -.118), (.055, .018), (.016, .018)]
        if sign > 0:  # XZ outline must face along the run (+Y).
            section.reverse()
        frame.sweep('metal', [[(x+sign*u, y, spring+z) for u, z in section]
                              for y in (-.40, d+.40)])
        for y in bearings:
            frame.box('cream', x+sign*.086, y, (wall-.27)/2, .325, .46, wall-.27, .028)
            mid.box('metal', x+sign*.135, y, wall-.48, .40, .56, .21)
            for direction in (-1, 1):
                if 0 < y+direction < d:
                    mid.tube('metal', [(x+sign*.152, y, wall-1.38),
                                       (x+sign*.152, y+direction*1.17, wall-.36)], .067)
        for a, b in zip(bearings, bearings[1:]):
            mid.box('metal', x+sign*.042, (a+b)/2, wall/2, .135, .19, wall-.58)
        # Drain on the pier, not across the passage.
        for y in bearings[1:-1]:
            mid.sweep('metal', [[(x+sign*offset+dx, y+.35+dy, z)
                                 for dx, dy in ((-.06, -.06), (.06, -.06), (.06, .06), (-.06, .06))]
                                for offset, z in ((.11, .24), (.09, wall-.65), (.27, wall-.12))])
    frame.link('Arch_'+key+'_Ribs', collection)
    mid.link('ArchMid_'+key+'_Truss', collection)


def _replace(obj, batch, keep, scale):
    """Reuse the imported node and mesh names. Retain only surveyed sign artwork."""
    from mathutils import Vector
    mesh = obj.data
    # _Batch emits world metres; keep the original object's transform intact.
    inv = obj.matrix_world.inverted()
    batch.verts = [tuple(inv @ Vector(v)) for v in batch.verts]
    if keep:
        # R also uses rim on window sills and parapets. Only the ten emblems
        # are entirely above 12.7 raw (12.2 + .49 parapet, lowest emblem 12.79).
        saved = {}
        for poly in mesh.polygons:
            if mesh.materials[poly.material_index].name.split('.')[0] != keep:
                continue
            if any((obj.matrix_world @ mesh.vertices[i].co).z < 12.7*scale for i in poly.vertices):
                continue
            for i in poly.vertices:
                if i not in saved:
                    saved[i] = len(batch.verts)
                    batch.verts.append(tuple(mesh.vertices[i].co))
            batch.face(keep, *(saved[i] for i in poly.vertices))
        if not saved:
            raise ValueError(f'R2 roof artwork missing on {obj.name}')
    mesh.clear_geometry()
    mesh.materials.clear()
    mesh.from_pydata(batch.verts, [], batch.faces)
    for mat in batch.materials:
        mesh.materials.append(mat)
    mesh.polygons.foreach_set('material_index', batch.indices)
    mesh.update()


def populate(collection, layout, convert, make_mat):
    """Replace only the three known survey proxies; the caller owns UV and AO."""
    import bpy
    objects = {key: bpy.context.scene.objects[key] for key in ('F', 'R', 'H')}
    for key, obj in objects.items():
        if obj.type != 'MESH' or obj.data.users != 1 or len(obj.data.polygons) != layout['groups'][key]['triangles']:
            raise ValueError(f'Unexpected R2 proxy {key}; refusing to overwrite a modified mesh')
    palette = {key: bpy.data.materials[key] for key in (
        'warm', 'wine', 'brick', 'cream', 'rim', 'roof', 'slate', 'ash', 'glass',
        'dark', 'aqua', 'azure', 'peach')}
    palette['metal'] = make_mat('Mat_LandmarkSteel', (.102, .145, .18), .39, .53)
    p = math.dist(convert(0, 0, 0), convert(1600, 0, 0))/1600
    s, blocks = layout['uniformScale'], layout['blocks']

    def part():
        return _Part(convert, palette)

    for key, obj in objects.items():
        core = part()
        if key == 'H':
            for span in ('H1', 'H2'):
                _vault(core, part, span, blocks[span], p, s, collection)
        else:
            _school(core, part, blocks, p, s, collection, key == 'F')
        _replace(obj, core, {'F': 'wine', 'R': 'rim'}.get(key), s)
