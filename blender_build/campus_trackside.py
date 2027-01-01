"""Photo-led sports details. Survey coordinates are in R2 pixels, heights in metres.
The modular fence has an illustrative layout shared with the walking collision layer.
"""
import json
import math
from pathlib import Path

from campus_street_details import _Batch
from campus_landscape import _Surface

PLAN = json.loads((Path(__file__).resolve().parents[1] / 'godot-campus/data/trackside.json').read_text())


def _wire_material(make_mat):
    # One repeatable open wire cell group, not thousands of opaque wire cylinders.
    import bpy
    import numpy as np
    mat = make_mat('Mat_TrackWire', (.055, .24, .135), .61, .24, double_sided=True)
    y, x = np.indices((256, 256))
    pixels = np.ones((256, 256, 4), dtype=np.float32)
    pixels[:, :, :3] = (.072, .235, .135)
    pixels[:, :, 3] = ((x % 32 < 3) | (y % 64 < 3))
    image = bpy.data.images.new('Welded mesh', width=256, height=256, alpha=True)
    image.pixels.foreach_set(pixels.ravel()); image.update(); image.pack()
    nt = mat.node_tree
    tex = nt.nodes.new('ShaderNodeTexImage'); tex.image = image
    cut = nt.nodes.new('ShaderNodeMath'); cut.operation = 'GREATER_THAN'; cut.inputs[1].default_value = .36
    bsdf = nt.nodes.get('Principled BSDF')
    nt.links.new(tex.outputs['Color'], bsdf.inputs['Base Color'])
    nt.links.new(tex.outputs['Alpha'], cut.inputs[0]); nt.links.new(cut.outputs[0], bsdf.inputs['Alpha'])
    return mat


def _fences(collection, convert, make_mat):
    steel = make_mat('Mat_CourtEnamel', (.067, .224, .13), .56, .26)
    gold = make_mat('Mat_FieldPanel', (.73, .52, .21), .74)
    wire = _wire_material(make_mat)
    unit = (convert(100, 0, 0) - convert(0, 0, 0)).length/100
    height = PLAN['height_m']
    for i, (x0, z0, x1, z1) in enumerate(PLAN['fence_runs']):
        dx, dz = x1-x0, z1-z0
        assert (dx == 0) != (dz == 0)
        length = math.hypot(dx, dz) * unit
        count = round(length/2.78)
        pitch = length/count
        frame, grid = _Batch(convert), _Surface()
        frame.at(x0, z0, .02, math.degrees(math.atan2(-dz, dx)))
        for j in range(count+1):
            x = j*pitch
            frame.box(steel, x, 0, height*.5, .059, .059, height)
            frame.box(steel, x, 0, height, .066, .066, .026)
            if j == count:
                continue
            for h in (.115, height-.062):
                frame.box(steel, x+pitch*.5, 0, h, pitch-.055, .033, .036)
            def at(u, h):
                return tuple(convert(x0+dx*u/length, h+.02, z0+dz*u/length))
            l, r = x+.028, x+pitch-.028
            grid.quad([at(l,.125), at(r,.125), at(r,height-.068), at(l,height-.068)],
                      (0,0,6,4), (.72,.74,.71), (1,1,1))
            # Occasional clipped notice sheets on the playing-field side.
            if j == 3 or (i % 2 == 0 and j == count-3):
                cx = x+.48*pitch
                frame.box(gold, cx, -.034, 1.18, .86, .028, .54, .014)
                for sx in (-.36, .36):
                    frame.box(steel, cx+sx, -.052, 1.42, .023, .016, .054)
        frame.link('Arch_T_Fence_%d' % i, collection)
        grid.link('ArchMid_T_Wire_%d' % i, collection, wire)


def _track(collection, convert, make_mat):
    """Preserve the surveyed continuous eight-lane loops. Narrow the paint about
    each centreline, lower it onto the rubber and add straight-line meet marks."""
    import bpy
    obj = bpy.data.objects['T']
    mesh = obj.data
    lanes = {j for face in mesh.polygons if mesh.materials[face.material_index].name.split('.')[0] == 'line'
             for j in face.vertices}
    if not lanes:
        raise ValueError('Expected the R2 running loops')
    unit = (convert(100, 0, 0)-convert(0, 0, 0)).length/100
    origin = convert(1353, 0, 440)
    inverse = obj.matrix_world.inverted()
    seen = set()
    for index in lanes:
        p = obj.matrix_world @ mesh.vertices[index].co
        x = (p.x-origin.x)/unit
        y = (p.y-origin.y)/unit
        d = y - max(-139, min(139, y))
        radius = math.hypot(x, d)
        lane = round((radius-118)/4.3)
        mid = 118+4.3*lane
        if not (0 <= lane <= 8 and abs(radius-mid) < .31):
            raise ValueError('Unexpected R2 lane cross-section')
        seen.add(lane)
        delta = (mid-radius)*.636*unit/radius
        p.x += x*delta; p.y += d*delta; p.z = .0695
        mesh.vertices[index].co = inverse @ p
    assert len(seen) == 9
    mesh.update()
    paint = make_mat('Mat_TrackStripe', (.82,.78,.70), .86)
    yellow = make_mat('Mat_TrackExchange', (.91,.57,.097), .77)
    batch = _Batch(convert)
    for edge, direction, pos in [(1235,-1,537), (1471,1,343)]:
        batch.at(edge, pos, .071)
        step = direction*4.3*unit
        batch.box(paint, 4*step, 0, .001, abs(step)*8+.052,.058,.002)
        for lane in range(8):
            # Short yellow ticks on the approach side of the line, no floating decals.
            for k in (0, 1):
                batch.box(yellow, step*(lane+.5), direction*(2.1+k*2.4), .002,.21,.045,.003)
            batch.box(paint, step*(lane+.5), direction*7.7, .002,.39,.051,.003)
    batch.link('Arch_T_Exchange', collection)


def _flags(collection, convert, make_mat):
    steel = make_mat('Mat_FieldSilver', (.52, .56, .56), .36, .7)
    stone = make_mat('Mat_FieldPlinth', (.45, .415, .39), .77)
    cloth = [make_mat('Mat_Pennant_' + str(i), tint, .82, double_sided=True)
             for i, tint in enumerate(((.20, .42, .62), (.57, .024, .019), (.86, .52, .055)))]
    left, right, north, south = PLAN['flag_base']
    x, z = (left+right)*.5, (north+south)*.5
    unit = (convert(100, 0, 0)-convert(0, 0, 0)).length/100
    base = _Batch(convert)
    base.at(x, z, .064)
    width, depth = (right-left)*unit, (south-north)*unit
    for level in range(3):
        base.box(stone, 0, 0, .08+.16*level, width-.27*level, depth-.24*level, .16, .045)
    for i, px in enumerate(PLAN['poles']):
        base.at(px, z, .064)
        top = 11.6 if i == 1 else 10.4
        base.tube(steel, [(0, 0, .48), (0, 0, top)], .057, 12)
        base.tube(steel, [(0, 0, .48), (0, 0, .69)], .122, 12)
        base.tube(steel, [(0, 0, top), (0, 0, top+.082)], .075, 10)
        # A soft fold weighs the free end down in the light evening breeze.
        for j in range(19):
            u = j/18
            for k in range(8):
                v = k/7
                wave = math.sin(9*u-1.7*v+i*.49)
                vertex = base.vertex(.052+u*(1.58-.13*v), u*(wave*.16-.45),
                                     top-.15-v*.98-.64*u*u+.09*wave*u)
                if k and j:
                    base.face(cloth[i], vertex-9, vertex-8, vertex, vertex-1)
    base.link('Arch_T_Flags', collection)


def populate(collection, convert, make_mat):
    _track(collection, convert, make_mat)
    _flags(collection, convert, make_mat)
    _fences(collection, convert, make_mat)
    print('Trackside: 8 continuous lanes, 2 finish lines, %d fence runs' % len(PLAN['fence_runs']))
