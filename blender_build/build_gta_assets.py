"""Blender 4.2 campus characters, vehicles and optional studio previews.

The public costumes share StudentRig and a 768px planar eyelid map.
The part-node version of the sailor is available for further Blender authoring.
"""
import math
import os
import sys
from pathlib import Path

import bpy
import bmesh
from mathutils import Euler, Matrix, Vector

argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
TEX_DIR = Path(argv[0] if len(argv) >= 1 else "tex_work").resolve()
OUT_DIR = Path(argv[1] if len(argv) >= 2 else "blender_out").resolve()
OUT_DIR.mkdir(parents=True, exist_ok=True)


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def ensure_collection(name: str):
    if name in bpy.data.collections:
        return bpy.data.collections[name]
    col = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(col)
    return col


def link_obj(obj, col):
    for c in list(obj.users_collection):
        c.objects.unlink(obj)
    col.objects.link(obj)
    return obj


def load_img(name: str, non_color: bool = False):
    p = TEX_DIR / name
    img = bpy.data.images.load(str(p), check_existing=True)
    img.colorspace_settings.name = "Non-Color" if non_color else "sRGB"
    img.pack()
    return img


def make_mat(name: str, color=(0.8, 0.8, 0.8, 1.0), roughness=0.65, metallic=0.0, sss=0.0, tex_img=None, alpha=1.0, em=None, em_str=0.0, double_sided=False, coat=0.0, coat_rough=0.06):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    m.use_backface_culling = not double_sided
    nt = m.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if "Coat Weight" in bsdf.inputs and coat > 0.0:
        bsdf.inputs["Coat Weight"].default_value = coat
        bsdf.inputs["Coat Roughness"].default_value = coat_rough
    if "Subsurface Weight" in bsdf.inputs:
        bsdf.inputs["Subsurface Weight"].default_value = sss
    if "Subsurface Scale" in bsdf.inputs and sss > 0.0:
        bsdf.inputs["Subsurface Scale"].default_value = 0.014
    if tex_img is not None:
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = tex_img
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    else:
        bsdf.inputs["Base Color"].default_value = color
    if alpha < 0.999:
        bsdf.inputs["Alpha"].default_value = alpha
        m.blend_method = "BLEND"
    if em is not None and "Emission Color" in bsdf.inputs:
        bsdf.inputs["Emission Color"].default_value = em
        bsdf.inputs["Emission Strength"].default_value = em_str
    return m


def new_mesh_obj(name: str, col, mat, parent=None, loc=(0.0, 0.0, 0.0), rot=(0.0, 0.0, 0.0)):
    me = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, me)
    link_obj(obj, col)
    if parent is not None:
        obj.parent = parent
    obj.location = Vector(loc)
    obj.rotation_euler = Euler(rot)
    if mat is not None:
        obj.data.materials.append(mat)
    return obj


def smooth_subsurf(obj, levels=2, apply_mod=True):
    for p in obj.data.polygons:
        p.use_smooth = True
    if levels > 0:
        mod = obj.modifiers.new("Subsurf", "SUBSURF")
        mod.levels = levels
        mod.render_levels = levels
        if apply_mod:
            bpy.context.view_layer.objects.active = obj
            obj.select_set(True)
            bpy.ops.object.modifier_apply(modifier=mod.name)
            obj.select_set(False)
    for p in obj.data.polygons:
        p.use_smooth = True
    return obj


def bevel_auto(obj, width=0.05, segments=3):
    for p in obj.data.polygons:
        p.use_smooth = True
    mod = obj.modifiers.new("AutoBevel", "BEVEL")
    mod.width = width
    mod.segments = segments
    mod.limit_method = "ANGLE"
    mod.angle_limit = math.radians(28.0)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.modifier_apply(modifier=mod.name)
    obj.select_set(False)
    for p in obj.data.polygons:
        p.use_smooth = True
    return obj


def loft_rings(bm, rings, cap_bottom=True, cap_top=True, closed_u=True):
    v_rings = [[bm.verts.new(Vector(pt)) for pt in ring] for ring in rings]
    n = len(v_rings[0])
    for r_i in range(len(v_rings) - 1):
        r0, r1 = v_rings[r_i], v_rings[r_i + 1]
        max_k = n if closed_u else n - 1
        for k in range(max_k):
            kn = (k + 1) % n
            bm.faces.new((r0[k], r0[kn], r1[kn], r1[k]))
    if cap_bottom and closed_u:
        bm.faces.new(list(reversed(v_rings[0])))
    if cap_top and closed_u:
        bm.faces.new(v_rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)


def ell_ring(z, rx, ry, cx=0.0, cy=0.0, segs=32, front_pinch=0.0, back_flat=0.0):
    pts = []
    for i in range(segs):
        ang = 2.0 * math.pi * i / segs
        ca, sa = math.cos(ang), math.sin(ang)
        pts.append((cx + rx * ca, cy + ry * sa * (1.0 + front_pinch if sa > 0 else 1.0 - back_flat), z))
    return pts


def _apply_cylindrical_uv(obj, z_min, z_max, hair=False):
    """Project the finished mesh, keeping the wrap seam behind the body."""
    mesh = obj.data
    uv = (mesh.uv_layers.active or mesh.uv_layers.new(name="UVMap")).data
    dz = z_max - z_min
    for poly in mesh.polygons:
        # Unwrap each corner relative to the centre of its face. Otherwise a
        # single narrow quad across the seam displays the entire front texture.
        center = math.atan2(poly.center.x, poly.center.y) / math.tau
        for li in poly.loop_indices:
            co = mesh.vertices[mesh.loops[li].vertex_index].co
            angle = math.atan2(co.x, co.y) / math.tau
            angle += round(center - angle)
            u = .5 + angle if hair else .5 - angle
            v = max(.01, min(.99, (co.z - z_min) / dz))
            uv[li].uv = (u, v)


def _apply_hair_uv(obj):
    _apply_cylindrical_uv(obj, -.07, .25, hair=True)


def build_sculpted_head(col, parent_torso, loc_on_torso, mat_face, mat_skin, mat_hair, variant="languang"):
    head = bpy.data.objects.new("Head", None)
    link_obj(head, col)
    head.parent = parent_torso
    head.location = Vector(loc_on_torso)
    boy = variant == "boy"

    # Head-local dimensions below are in mm. Keep the chin forward, with a
    # distinct jaw and nape rather than continuing the skull sphere under the face.
    def mm(point):
        return Vector(point) * .001

    def surface(name, parent, mat, rings, levels=1, **caps):
        obj = new_mesh_obj(name, col, mat, parent=parent)
        bm = bmesh.new()
        loft_rings(bm, [[mm(p) for p in row] for row in rings], **caps)
        bm.to_mesh(obj.data)
        bm.free()
        smooth_subsurf(obj, levels=levels)
        if name == "Hair_Crown":
            _apply_hair_uv(obj)
        return obj

    # z from the texture origin, transverse radius, front and rear profile.
    # Denser rows at the mouth, nose and lids let the light follow the painting.
    profile = [
        (-96, 10, 63, 38), (-94, 22, 73, 17), (-87, 37, 79, -12),
        (-75, 52, 82, -48), (-64, 61, 83, -67), (-59, 65, 84, -72),
        (-55, 70, 85, -76), (-51, 72, 86, -80), (-45, 75, 87, -84),
        (-39, 78, 89, -88), (-34, 80, 90, -91), (-30, 81, 91, -93),
        (-26, 82, 92, -95), (-20, 83, 93, -97), (-14, 84, 94, -99),
        (-11, 84, 94, -100), (-8, 84, 94, -100), (-5, 84, 94, -101),
        (-2, 84, 94, -101), (1, 84, 94, -101), (5, 84, 94, -102),
        (11, 84, 95, -102), (18, 84, 96, -101), (32, 83, 94, -99),
        (51, 79, 86, -94), (70, 69, 72, -82), (87, 55, 55, -66),
        (100, 36, 34, -46), (107, 15, 10, -21), (108, 5, 0, -10),
    ]
    def bump(dx, dz, w, h):
        return math.exp(-((dx / w)**2 + (dz / h)**2))

    # Reserve the tightest sampling for the nose and eyes. The covered back
    # of the cranium needs far fewer columns than the visible facial features.
    angles = [i * .052 for i in range(-15, 16)]
    angles.extend(.78 + (math.tau - 1.56) * i / 20 for i in range(1, 20))
    rows = []
    for z, width, front, rear in profile:
        row = []
        jaw = bump(0, z + 77, 1, 23)
        for angle in angles:
            x = width * math.sin(angle) * (1.035 + .06 * jaw if boy else 1.)
            y = (front + rear + (front - rear) * math.cos(angle)) / 2
            if math.cos(angle) > 0:
                eye = abs(x) - (32 if boy else 31)
                # Low, continuous lid relief remains smooth when the shader blinks.
                relief = 8.6 * bump(abs(x) - 46, z + 23, 27, 24)
                relief += 3.6 * bump(eye, z - 13, 24, 12)
                relief -= 2.6 * bump(eye, z + 4, 20, 11)
                relief += 3.2 * bump(eye, z + 6, 13, 7)
                relief += 1.2 * bump(eye, z + 1, 15, 2.7)
                relief += 5 * bump(x, z + 10, 10, 24) + (12 if boy else 10) * bump(x, z + 27, 9, 9)
                relief += 3.7 * bump(abs(x) - 7.5, z + 31, 5.3, 4.9)
                relief -= 1.4 * bump(x, z + 37, 10, 3.6)
                t = x / (23 if boy else 21.5)
                lip = z + 54 - (3.1 if boy else 3.8) * t*t + .72 * t
                relief += 3.8 * bump(x, lip, 20, 7.7) - 1.8 * bump(x, lip, 19, 1.7)
                relief += 1.2 * bump(x, lip + 3.3, 13, 2.6)
                relief -= 1.5 * bump(abs(t) - 1, lip, .21, 3.6)
                relief += 2.2 * bump(x, z + 78, 18, 11)
                y += relief * min(1., 3 * math.cos(angle))
            row.append((x, y, z))
        rows.append(row)
    face = surface("Head_Face", head, mat_face, rows)
    face.location.z = .115
    mesh = face.data
    uv = mesh.uv_layers.new(name="UVMap").data
    for poly in mesh.polygons:
        # Split at polygon boundaries; never interpolate across the painted
        # eyes/mouth on triangles wrapping around the back of the skull.
        front = poly.center.y > .018
        for li in poly.loop_indices:
            co = mesh.vertices[mesh.loops[li].vertex_index].co
            uv[li].uv = (.5 - co.x / .205, .505 + co.z / .220) if front else (.06, .08)

    for side, label in ((-1, "L"), (1, "R")):
        ear_x = 85 if boy else 82
        surface("Ear_" + label, head, mat_skin, [
            ell_ring(z, w, d, side * (ear_x + offset), y, 14)
            for z, w, d, offset, y in ((77, 4, 5, 1, 6), (83, 9, 10, 2, 6),
                (104, 12, 15, 2, 2), (123, 11, 13, 1, -2), (129, 5, 7, 0, -2))
        ])

    # A continuous swept hairline, with a high part and a tucked-in rim. The
    # cap covers the scalp even while HairBack is swinging on its own joint.
    part = -.39 if boy else (.19 if variant == "jk" else -.28)

    def hairline(a):
        front = (176 if boy else 164) + 12 * math.exp(-((a - part) / .25)**2)
        temple = min(1., max(0., (abs(a) - .59) / .96))
        nape = min(1., max(0., (abs(a) - 1.46) / .93))
        return front * (1 - temple) + 121 * temple - (60 if boy else 71) * nape

    def scalp(a, z, lift=0):
        span = math.sqrt(max(0, 1 - ((z - 122) / 118)**2))
        sweep = a * 11 + z * .042
        fullness = 1. + .022 * math.cos(sweep) + .009 * math.sin(2 * sweep)
        rx = (99 if boy else 97) * span * fullness + lift
        ry = (110 if math.cos(a) > 0 else 114) * span * fullness + lift
        return (rx * math.sin(a), ry * math.cos(a) - 4, z)

    crown = []
    for frac, lift in ((0, -13), (0, -2), (.035, 0), (.14, 0), (.3, 0),
                       (.47, 0), (.63, 0), (.77, 0), (.88, 0), (.96, 0), (.995, 0)):
        row = []
        for i in range(48):
            a = math.tau * (i / 48 - .5)
            start = hairline(a)
            row.append(scalp(a, start + frac * (240 - start), lift))
        crown.append(row)
    surface("Hair_Crown", head, mat_hair, crown, cap_bottom=False)

    # Every swept lock has a lengthwise UV chart. The painted grain follows
    # its bend even where two locks overlap in the frontal projection.
    fringe = new_mesh_obj("Hair_Fringe", col, mat_hair, parent=head)
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")

    def fringe_lock(start, end, tip, width, lift, seed):
        rows = []
        for t, span, depth in ((0, .37, -5), (.18, .8, 2), (.42, 1., 5), (.66, .88, 6),
                                (.83, .55, 6), (.95, .27, 3), (1, .035, 1)):
            center = start + (end - start) * t**1.46
            z = (230 - seed % 4 * 2) * (1 - t) + tip * t
            row = []
            for k in range(8):
                theta = math.tau * k / 8
                a = center + width * span * math.sin(theta)
                offset = depth + span * (lift + 6 * math.cos(theta))
                row.append(mm(scalp(a, z, offset)))
            rows.append(row)
        first_face = len(bm.faces)
        loft_rings(bm, rows)
        bm.faces.ensure_lookup_table()
        bm.verts.index_update()
        first_vertex = len(bm.verts) - 8 * len(rows)
        for i in range(first_face, len(bm.faces)):
            for loop in bm.faces[i].loops:
                index = loop.vert.index - first_vertex
                u = .5 + .16 * math.sin(seed * 5) + .21 * width * math.sin(index % 8 * math.tau / 8)
                loop[uv].uv = (u, .96 - .085 * (index // 8))

    # Layer small, offset points over broad masses, keeping the eyes clear.
    if variant == "jk":
        locks = [(-.13, 136, .115), (-.39, 144, .235), (-.70, 126, .25),
                 (-.98, 88, .225), (.37, 149, .145), (.62, 138, .19),
                 (.93, 100, .235), (1.22, 87, .2), (.027, 143, .066)]
    elif boy:
        locks = [(-.56, 161, .18), (-.86, 140, .24), (-1.09, 117, .24),
                 (.02, 151, .215), (.36, 147, .265), (.72, 151, .265),
                 (1.04, 134, .22), (.185, 143, .101), (.54, 151, .14)]
    else:
        locks = [(-.49, 158, .15), (-.71, 140, .24), (-1.02, 119, .25),
                 (.12, 152, .19), (.49, 147, .255), (.79, 136, .27),
                 (1.16, 96, .245), (.25, 144, .079)]
    for i, (end, tip, width) in enumerate(locks):
        start = part + (end - part) * .38
        fringe_lock(start, end, tip, width, 2 if i < 7 else 5, i)
    bm.to_mesh(fringe.data)
    bm.free()
    smooth_subsurf(fringe, levels=1)

    hair_back = bpy.data.objects.new("HairBack", None)
    link_obj(hair_back, col)
    hair_back.parent = head
    hair_back.location = mm((0, -40, 145))

    def lock(name, path, side=1, parent=hair_back, mat=mat_hair):
        # Control points are always in head coordinates; keep the existing pivot.
        origin = parent.location * 1000 if parent == hair_back else Vector()
        rows = [ell_ring(z - origin.z, w, d, side * x, y - origin.y, 10)
                for x, y, z, w, d in path]
        obj = surface(name, parent, mat, rows)
        if mat == mat_hair:
            # Measure across the local centreline, so long tails do not inherit
            # a cylindrical projection centred on the back of the neck.
            mesh = obj.data
            uv = mesh.uv_layers.new(name="UVMap").data
            vertex_uv = {}
            for vertex in mesh.vertices:
                z = vertex.co.z * 1000 + origin.z
                for left, right in zip(path, path[1:]):
                    if z >= right[2]:
                        break
                f = max(0., min(1., (z - left[2]) / (right[2] - left[2])))
                cx = side * (left[0] + f * (right[0] - left[0]))
                vertex_uv[vertex.index] = (.5 + (vertex.co.x * 1000 - cx) / 315,
                                           .12 + .72 * (z - path[-1][2]) / (path[0][2] - path[-1][2]))
            for loop in mesh.loops:
                uv[loop.index].uv = vertex_uv[loop.vertex_index]
        return obj

    for side, label in ((-1, "L"), (1, "R")):
        lock("SideLock_" + label, [(74, 42, 189, 11, 12), (85, 46, 155, 14, 16),
             (88, 38, 124, 10, 12), (85, 32, 93 if boy else 75, 7, 9),
             (82 if boy else 74, 36, 86 if boy else 42, 2, 3)], side, head)
        if not boy:
            lock("SideWisp_" + label, [(70, 58, 161, 9, 9), (78, 56, 127, 8, 7),
                 (76, 54, 96, 6, 6), (69, 60, 69, 4, 5), (67, 55, 52 + side * 7, 1, 1)], side, head)

    lock("HairBack_Mantle", [(0, -68, 194, 40, 17), (0, -71, 162, 72, 42),
         (0, -75, 116, 75, 46), (0, -70, 75, 69, 42),
         (0, -56, 44 if boy else 31, 51, 25), (0, -40, 37 if boy else 19, 32, 14)])
    if not boy:
        tie_mat = (bpy.data.materials["Mat_JKCrimson"] if variant == "jk" else
                   make_mat("Mat_HairTieNavy", (.065, .125, .245, 1), roughness=.64))
    if variant == "languang":
        lock("HairTie", [(0, -119, 122, 19, 13), (0, -127, 113, 24, 19),
                         (0, -130, 98, 22, 17)], mat=tie_mat)
        lock("Nape_0", [(0, -116, 128, 12, 12), (0, -130, 103, 19, 15),
             (0, -148, 76, 36, 24), (0, -155, 15, 43, 29), (6, -156, -63, 37, 22),
             (15, -151, -130, 26, 16), (5, -150, -177, 5, 6)])
        for i in range(1, 7):
            t = (i - 3.5) / 2.5
            lock(f"Nape_{i}", [(t*9, -133, 110, 5, 6), (t*27, -151, 77, 12, 13),
                 (t*35, -171 + t*t*14, 2, 14, 14), (t*29 + 9, -171 + t*t*13, -89, 11, 10),
                 (t*31 + 4, -153, -173 + 25*t*t + 9*math.sin(i*2), 2, 3)])
    elif variant == "jk":
        for side, label in ((-1, "L"), (1, "R")):
            lock("HairTie_" + label, [(72, -66, 115, 16, 13), (78, -77, 103, 23, 20),
                 (81, -86, 94, 18, 15)], side, mat=tie_mat)
            lock("TwinTail_" + label, [(70, -60, 118, 15, 15), (80, -85, 98, 16, 14),
                 (90, -122, 64, 33, 27), (102, -153, 0, 35, 24), (118, -158, -145, 29, 21),
                 (106, -159, -235, 21, 14), (93, -152, -272, 4, 4)], side)
            # Uneven, curved ends keep a clear silhouette against the shoulder.
            for i in (-1, 1):
                lock(f"TailLayer_{label}_{i}", [
                    (77, -83, 107, 6, 7), (88 + i*11, -131, 66, 16, 15),
                    (104 + i*20, -167, 4, 19, 14), (119 + i*25, -167, -118, 16, 13),
                    (107 + i*26, -169, -198, 12, 10), (98 + i*24, -154, -248 + i*16 + side*7, 2, 2),
                ], side)

    if variant == "languang":
        mat_clip = make_mat("Mat_HairClip", (.80, .70, .45, 1), roughness=.34, metallic=.55)
        clip = new_mesh_obj("HairClip", col, mat_clip, parent=head, loc=mm((-70, 73, 176)),
                            rot=(0, -.29, .85))
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1., matrix=Matrix.Diagonal((.029, .006, .005, 1)))
        bm.to_mesh(clip.data)
        bm.free()
        bevel_auto(clip, width=.002, segments=3)

        # The bridge follows the nose, and the arms flare out around the
        # cheekbones before returning over the ears (not through the eyes).
        mat_wire = make_mat("Mat_GlassesWire", (.095, .058, .049, 1), roughness=.38, metallic=.38)
        mat_lens = make_mat("Mat_GlassesLens", (.88, .95, 1, 1), roughness=.38, alpha=.055,
                            double_sided=True)
        gl = bpy.data.objects.new("Glasses", None)
        link_obj(gl, col)
        gl.parent = head
        gl.location = mm((0, 106, 109))
        wire = new_mesh_obj("Glasses_Frame", col, mat_wire, parent=gl)
        lens = new_mesh_obj("Glasses_Lens", col, mat_lens, parent=gl)
        gbm, lbm = bmesh.new(), bmesh.new()
        for side in (-1, 1):
            rim = []
            for k in range(40):
                a = math.tau * k / 40
                u, v = math.cos(a), math.sin(a)
                x, z = side * 32 + 24 * u, 18 * v
                rim.append((x, z))
            # Closed oval cross section with continuous normals, including the inner edge.
            loops = [[gbm.verts.new(mm((x + r * (x - side * 32) / 24, y, z + r * z / 18)))
                      for x, z in rim] for r, y in ((1, 0), (.65, .92), (-.65, .92),
                                                    (-1, 0), (-.65, -.92), (.65, -.92))]
            for a, b in zip(loops, loops[1:] + loops[:1]):
                for k in range(len(rim)):
                    gbm.faces.new((a[k-1], a[k], b[k], b[k-1]))
            lbm.faces.new([lbm.verts.new(mm((x, 0, z))) for x, z in reversed(rim)])
            path = [(54, 0, 4), (57, 0, 4), (64, 0, 4), (87, -20, 5),
                    (93, -60, 7), (92, -107, 7), (90, -121, -3)]
            loft_rings(gbm, [[mm((side * (x + 1.4 * math.cos(a)), y + math.cos(a), z + 1.4 * math.sin(a)))
                              for a in (math.tau * k / 8 for k in range(8))] for x, y, z in path])
        bridge = []
        for x in (-10, -8, -5, 0, 5, 8, 10):
            section = ell_ring(x, 1.4, 1.3, 6 - .035*x*x, 0, 8)
            bridge.append([mm((x, y, z)) for z, y, _ in section])
        loft_rings(gbm, bridge)
        gbm.to_mesh(wire.data)
        lbm.to_mesh(lens.data)
        gbm.free()
        lbm.free()
        smooth_subsurf(wire, levels=0)

    elif variant == "jk":
        for side in (-1, 1):
            # Paired red ribbon ends at the actual tie points.
            lock(f"HairRibbon_{side}", [(78, -88, 112, 6, 5), (86, -100, 106, 15, 6),
                 (109, -108, 95, 15, 6), (126, -112, 82, 11, 4), (132, -110, 74, 8, 3)],
                 side, mat=tie_mat)

    return head


def build_arm_and_hand(col, name, parent_torso, side, shoulder_loc, mat_sleeve, mat_skin, mat_cuff=None, cuff_h=0.0):
    arm = bpy.data.objects.new(name, None)
    link_obj(arm, col)
    arm.parent = parent_torso
    arm.location = Vector(shoulder_loc)
    arm.rotation_euler = Euler((0.0, side * (.06 if mat_cuff else .09), 0.0))

    # Lengths in mm from shoulder pivot, offsets positive towards the palm.
    def rings(profile, segs=12):
        return [ell_ring(-depth*.001, w*.001, d*.001, side*x*.001, y*.001, segs)
                for depth, w, d, x, y in profile]

    def part(suffix, mat, profile):
        obj = new_mesh_obj(name + suffix, col, mat, parent=arm)
        bm = bmesh.new()
        loft_rings(bm, rings(profile))
        bm.to_mesh(obj.data)
        bm.free()
        smooth_subsurf(obj, levels=1)

    part("_Sleeve", mat_sleeve, [
        (-50, 22, 29, 21, 0), (-38, 46, 50, 10, 0), (-6, 61, 60, 0, 0),
        (52, 57, 55, 0, 0), (155, 50, 51, 0, 0), (195, 51, 51, 0, -3),
        (222, 54, 54, 0, -5), (239, 47, 46, 0, -2), (256, 51, 49, 0, 3),
        (334, 45, 44, 0, 10), (381, 39, 40, 0, 14), (406, 41, 40, 0, 17),
        (422, 35, 36, 0, 18), (437, 34, 36, 0, 19), (440, 30, 32, 0, 19),
    ])
    if mat_cuff is not None and cuff_h > 0.0:
        part("_Cuff", mat_cuff, [(440 - cuff_h*1000, 43, 43, 0, 14), (390, 44, 44, 0, 15),
             (434, 40, 41, 0, 19), (442, 39, 40, 0, 19)])

    # One continuous wrist/palm surface, with softly curled finger pads. The
    # thumb is on the inside/front of each hand. Finger roots sit in the palm.
    hand = new_mesh_obj(name + "_Hand", col, mat_skin, parent=arm)
    bm = bmesh.new()
    loft_rings(bm, rings([(414, 23, 29, 0, 17), (442, 20, 25, 0, 19), (456, 18, 24, 0, 20),
         (479, 19, 32, 0, 20), (505, 16, 34, -1, 17), (528, 14, 32, 0, 15), (537, 9, 26, 1, 14)]))
    loft_rings(bm, rings([(467, 9, 9, 4, 36), (483, 12, 12, 9, 43), (504, 10, 11, 14, 52),
         (524, 9, 9, 17, 52), (536, 5, 6, 19, 47), (538, 2, 2, 19, 46)], 7))
    for y, length, r in ((-8, 43, 7), (7, 56, 7.7), (23, 60, 8), (39, 54, 7.7)):
        tip = 525 + length
        loft_rings(bm, rings([(512, 10, r, 0, y), (530, 10, r, 1, y),
             (tip-22, 8, r, 4, y-2), (tip-8, 7, r*.92, 11, y-4),
             (tip-2, 6, r*.72, 16, y-6), (tip, 2, 2, 18, y-7)], 7))
    bm.to_mesh(hand.data)
    bm.free()
    smooth_subsurf(hand, levels=1)
    return arm


def build_sneaker(bm_shoe, bm_sole, cx=0.0, z_sole=0.0):
    # A flatter tread, rounded toe box and padded collar. Extra support loops
    # prevent subdivision from shrinking the sole away from the upper.
    def ring(h, width, depth, offset):
        row = []
        for i in range(16):
            a = math.tau * i / 16
            t = math.sin(a)
            x = width * math.cos(a) * (1 + .12*t + .22*t*t)
            y = offset + depth*t
            row.append((cx + x*.001, y*.001, z_sole + (h + 8 * max(0., (y-115)/53)**2)*.001))
        return row

    loft_rings(bm_sole, [ring(0, 43, 112, 47), ring(0, 49, 117, 47),
                         ring(5, 50, 119, 47), ring(22, 50, 119, 47), ring(26, 48, 117, 47)])
    loft_rings(bm_shoe, [ring(17, 46, 115, 47), ring(28, 49, 117, 47),
                         ring(48, 47, 114, 46), ring(57, 45, 107, 40),
                         ring(63, 44, 86, 21), ring(92, 44, 64, 2),
                         ring(106, 45, 55, -4), ring(108, 39, 47, -4)])


def bind_student(col, hip):
    """Bind the sculpt in world space. Blend weights across each bending joint."""
    bpy.context.view_layer.update()
    parts = list(col.objects)
    armature = bpy.data.armatures.new("StudentSkeleton")
    rig = bpy.data.objects.new("StudentRig", armature)
    col.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    rig.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")

    def bone(name, head, tail, parent=None):
        b = armature.edit_bones.new(name)
        b.head, b.tail = head, tail
        if parent:
            b.parent = armature.edit_bones[parent]

    def pivot(name):
        return col.objects[name].matrix_world.translation.copy()

    bone("Hips", (0, 0, hip - .09), (0, 0, hip))
    bone("Torso", pivot("Torso"), pivot("Head"), "Hips")
    bone("Head", pivot("Head"), pivot("Head") + Vector((0, 0, .21)), "Torso")
    bone("HairBack", pivot("HairBack"), pivot("HairBack") + Vector((0, -.03, -.17)), "Head")
    knee = (hip + .09) * .5
    elbow = hip + .225
    for side in "LR":
        shoulder = pivot("Arm" + side)
        joint = Vector((shoulder.x * 1.12, .006, elbow))
        bone("Arm" + side, shoulder, joint, "Torso")
        bone("Forearm" + side, joint, (shoulder.x * 1.26, .014, hip - .06), "Arm" + side)
        thigh = pivot("Leg" + side)
        shin = (thigh.x, .002, knee)
        ankle = (thigh.x, 0, .09)
        bone("Leg" + side, thigh, shin, "Hips")
        bone("Shin" + side, shin, ankle, "Leg" + side)
        bone("Foot" + side, ankle, (thigh.x, .14, .05), "Shin" + side)
    bpy.ops.object.mode_set(mode="OBJECT")

    def ramp(h, center, span):
        return max(0., min(1., .5 + (center - h) / span))

    hair_pivot = pivot("HairBack").z
    for obj in parts:
        if obj.type != "MESH":
            continue
        owner = obj.parent
        while owner and owner.name not in armature.bones:
            owner = owner.parent
        name = owner.name if owner else "Hips"
        world = obj.matrix_world.copy()
        obj.parent = rig
        obj.matrix_parent_inverse = Matrix.Identity(4)
        obj.matrix_world = Matrix.Identity(4)
        obj.data.transform(world)
        groups = {}
        for v in obj.data.vertices:
            x, _, h = v.co
            weights = {name: 1.}
            if obj.name in ("Torso_Jacket", "Torso_JKBlouse"):
                # Let the hem stay at the hips while the upper body twists.
                w = ramp(h, hip + .025, .15)
                weights = {"Torso": 1-w, "Hips": w}
            elif name == "HairBack":
                # A rigid scalp and anchored roots; only loose lengths follow the swing.
                w = ramp(h, hair_pivot - .081, .100)
                weights = {"Head": 1-w, "HairBack": w}
            elif name.startswith("Arm"):
                w = ramp(h, elbow, .115)
                weights = {name: 1-w, "Forearm"+name[-1]: w}
            elif name.startswith("Leg"):
                w = ramp(h, knee, .145)
                foot = ramp(h, .117, .06)
                pelvis = 1 - ramp(h, hip - .028, .14)
                weights = {"Hips": pelvis, name: 1-w-pelvis,
                           "Shin"+name[-1]: w-foot, "Foot"+name[-1]: foot}
            elif obj.name == "Skirt":
                # Concentrate the cross-blend on the centre pleat. Fabric over
                # the outer thigh travels with that leg through the running pose.
                w = .95 * ramp(h, hip - .113, .21)
                left = max(0., min(1., .5 + x / .105))
                weights = {"Hips": 1-w, "LegL": left*w, "LegR": (1-left)*w}
            for joint_name, weight in weights.items():
                if weight > 0:
                    if joint_name not in groups:
                        groups[joint_name] = obj.vertex_groups.new(name=joint_name)
                    groups[joint_name].add([v.index], weight, "REPLACE")
        obj.modifiers.new("Skin", "ARMATURE").object = rig
    for obj in parts:
        if obj.type == "EMPTY":
            bpy.data.objects.remove(obj, do_unlink=True)
    bpy.context.view_layer.update()


def batch_student_meshes(col):
    """Combine parts after skinning, keeping material and shadow policy boundaries."""
    batches = {}
    for obj in col.objects:
        if obj.type == "MESH":
            # Godot turns off shadows on the fine fringe and glasses only.
            no_shadow = obj.name.startswith(("Glasses", "Hair_Fringe"))
            key = (tuple(mat.name for mat in obj.data.materials), no_shadow)
            batches.setdefault(key, []).append(obj)
    for parts in batches.values():
        if len(parts) < 2:
            continue
        bpy.ops.object.select_all(action="DESELECT")
        for obj in parts:
            obj.select_set(True)
        bpy.context.view_layer.objects.active = parts[0]
        bpy.ops.object.join()
    bpy.ops.object.select_all(action="DESELECT")


def build_languang_uniform_person(is_boy: bool = False, is_tommy: bool = False) -> None:
    clear_scene()
    if is_tommy:
        is_boy = True
    tag = "Hero_CampusPrint" if is_tommy else ("Hero_Boy" if is_boy else "Hero_Languang")
    col = ensure_collection(tag)

    face_img = load_img("student_boy.png" if is_boy else "student_girl.png")
    hair_img = load_img("hair_strand.png")
    uni_img = load_img("campus_print.png" if is_tommy else ("uniform_boy_languang.png" if is_boy else "uniform_languang_winter.png"))
    pants_img = load_img("pants_denim.png" if is_tommy else "pants_languang.png")

    mat_face = make_mat("Mat_Face", roughness=.68, sss=.08, tex_img=face_img)
    # Principled inputs are linear, unlike the sRGB complexion maps.
    skin = (.738, .412, .258, 1.) if is_boy else (.855, .509, .356, 1.)
    mat_skin = make_mat("Mat_Skin", skin, roughness=.68, sss=.09)
    mat_hair = make_mat("Mat_Hair", roughness=0.62, tex_img=hair_img, double_sided=True)
    mat_jacket = make_mat("Mat_CampusPrint" if is_tommy else "Mat_LanguangJacket", roughness=0.68 if is_tommy else 0.74, tex_img=uni_img)
    mat_navy_sl = make_mat("Mat_CottonSleeve" if is_tommy else "Mat_LanguangSleeveNavy", (.136, .069, .117, 1.) if is_tommy else (.012, .019, .043, 1.), roughness=0.86)
    mat_white_sl = make_mat("Mat_LanguangSleeveWhite", (.719, .738, .761, 1.), roughness=0.86)
    mat_gold_sl = make_mat("Mat_LanguangGold", (.84, .51, .043, 1.), roughness=0.60)
    mat_zip = make_mat("Mat_SilverZip", (0.82, 0.85, 0.90, 1.0), roughness=0.20, metallic=0.88)
    mat_pants = make_mat("Mat_DenimJeans" if is_tommy else "Mat_TrackPants", roughness=0.82, tex_img=pants_img)
    mat_shoe = make_mat("Mat_SneakerWhite", (0.36, 0.385, 0.40, 1.0), roughness=0.72)
    mat_sole = make_mat("Mat_SneakerSole", (0.085, 0.091, 0.10, 1.0), roughness=0.85)

    root = bpy.data.objects.new("HeroRoot", None)
    link_obj(root, col)

    hip_h = 0.92 if is_boy else 0.89
    torso = bpy.data.objects.new("Torso", None)
    link_obj(torso, col)
    torso.parent = root
    torso.location = Vector((0.0, 0.0, hip_h))

    w_sc = 1.08 if is_boy else 1.0
    j_obj = new_mesh_obj("Torso_Jacket", col, mat_jacket, parent=torso)
    bm = bmesh.new()
    rings = [
        ell_ring(-0.07, 0.156 * w_sc, 0.114, cy=0.0, segs=36, front_pinch=0.04),
        ell_ring(-0.046, 0.157 * w_sc, 0.115, segs=36),
        ell_ring(-0.026, 0.171 * w_sc, 0.124, segs=36),
        ell_ring(0.013, 0.155 * w_sc, 0.113, segs=36),
        ell_ring(0.05,  0.146 * w_sc, 0.106, cy=0.002, segs=36, front_pinch=0.04),
        ell_ring(0.20,  0.138 * w_sc, 0.098, cy=0.004, segs=36, front_pinch=0.05 if is_boy else 0.07),
        ell_ring(0.34,  0.160 * w_sc, 0.112, cy=0.006, segs=36, front_pinch=0.07 if is_boy else 0.15),
        ell_ring(0.46,  0.168 * w_sc, 0.108, cy=0.002, segs=36, front_pinch=0.06),
        ell_ring(0.51,  0.118 * w_sc, 0.088, cy=0.0, segs=36),
        ell_ring(0.54,  0.078, 0.073, cy=-0.002, segs=36),
        ell_ring(0.55,  0.067, 0.063, cy=-0.002, segs=36),
    ]
    loft_rings(bm, rings, cap_bottom=True, cap_top=True)
    bm.to_mesh(j_obj.data)
    bm.free()
    smooth_subsurf(j_obj, levels=1, apply_mod=True)
    _apply_cylindrical_uv(j_obj, -0.07, 0.57)

    if not is_tommy:
        ztab = new_mesh_obj("Torso_ZipPull", col, mat_zip, parent=torso, loc=(0.0, 0.112, 0.45))
        zbm = bmesh.new()
        bmesh.ops.create_cube(zbm, size=1.0, matrix=Matrix.Diagonal((0.012, 0.010, 0.026, 1.0)))
        zbm.to_mesh(ztab.data)
        zbm.free()
        bevel_auto(ztab, width=.002, segments=2)

    neck = new_mesh_obj("Torso_Neck", col, mat_skin, parent=torso)
    nbm = bmesh.new()
    loft_rings(nbm, [ell_ring(0.50, 0.047, 0.047, cy=-0.002, segs=24), ell_ring(.56, .046, .045, segs=24), ell_ring(.65, .041, .041, segs=24)])
    nbm.to_mesh(neck.data)
    nbm.free()
    smooth_subsurf(neck, levels=1, apply_mod=True)

    build_sculpted_head(col, torso, (0.0, 0.0, 0.56), mat_face, mat_skin, mat_hair, variant="boy" if is_boy else "languang")

    # Keep the shoulder sockets inside the jacket even when the arms swing.
    for side in (-1.0, 1.0):
        arm_name = "ArmL" if side < 0 else "ArmR"
        arm = build_arm_and_hand(col, arm_name, torso, side,
                                 (-side * (.165 if is_boy else .155), 0., .445),
                                 mat_skin if is_tommy else mat_navy_sl, mat_skin)
        if is_tommy:
            sleeve = new_mesh_obj(arm_name + "_ShortSleeve", col, mat_navy_sl, parent=arm)
            abm = bmesh.new()
            loft_rings(abm, [ell_ring(h, r, r, segs=14) for h, r in (
                (.053, .034), (.018, .070), (-.035, .066), (-.158, .057), (-.174, .057))])
            abm.to_mesh(sleeve.data)
            abm.free()
            smooth_subsurf(sleeve, levels=1)
        else:
            # Tailor the yoke into the sleeve. A single skin deforms across the
            # diagonal panel seam without overlapping cylinders at the shoulder.
            sleeve = col.objects[arm_name + "_Sleeve"]
            sleeve.data.materials.append(mat_white_sl)
            sleeve.data.materials.append(mat_gold_sl)
            for face in sleeve.data.polygons:
                if face.center.z > -.153:
                    face.material_index = 1
                if face.center.z > -.032:
                    face.material_index = 2

    # Legs tucked inside hip pelvis + crisp striped texture mapped cleanly!
    for side in (-1.0, 1.0):
        lname = f"Leg{'L' if side < 0 else 'R'}"
        leg = bpy.data.objects.new(lname, None)
        link_obj(leg, col)
        leg.parent = root
        leg.location = Vector((-side * 0.084, 0.0, hip_h))

        pant = new_mesh_obj(lname + "_Pants", col, mat_pants, parent=leg)
        pbm = bmesh.new()
        loft_rings(pbm, [
            ell_ring(0.06,  0.078, 0.078, segs=24),
            ell_ring(-0.10, 0.072, 0.072, segs=24),
            ell_ring(-0.32, 0.064, 0.065, cy=0.002, segs=24),
            ell_ring(-0.39, 0.067, 0.069, cy=0.009, segs=24),
            ell_ring(-0.43, 0.063, 0.061, cy=0.003, segs=24),
            ell_ring(-0.47, 0.065, 0.065, cy=-0.004, segs=24),
            ell_ring(-hip_h + 0.18, 0.054, 0.054, cy=-0.003, segs=24),
            ell_ring(-hip_h + 0.14, 0.062, 0.061, cy=0.005, segs=24),
            ell_ring(-hip_h + 0.12, 0.052, 0.052, cy=-0.002, segs=24),
            ell_ring(-hip_h + 0.07, 0.044, 0.044, cy=0.0, segs=24),
        ])
        pbm.to_mesh(pant.data)
        pbm.free()
        smooth_subsurf(pant, levels=1, apply_mod=True)
        _apply_cylindrical_uv(pant, -hip_h + 0.07, 0.06)

        shoe = new_mesh_obj(lname + "_Shoe", col, mat_shoe, parent=leg)
        sole = new_mesh_obj(lname + "_Sole", col, mat_sole, parent=leg)
        bm_sh, bm_so = bmesh.new(), bmesh.new()
        build_sneaker(bm_sh, bm_so, cx=0.0, z_sole=-hip_h)
        bm_sh.to_mesh(shoe.data)
        bm_so.to_mesh(sole.data)
        bm_sh.free()
        bm_so.free()
        smooth_subsurf(shoe, levels=1, apply_mod=True)
        smooth_subsurf(sole, levels=1, apply_mod=True)

    bind_student(col, hip_h)
    batch_student_meshes(col)
    out_glb = OUT_DIR / ("hero_vice_tommy.glb" if is_tommy else ("hero_boy_uniform.glb" if is_boy else "hero_languang_girl.glb"))
    bpy.ops.export_scene.gltf(filepath=str(out_glb), export_format="GLB", export_yup=True)
    print(f"Exported {out_glb}")


def build_hero_jk_girl(*, skinned=False) -> None:
    clear_scene()
    col = ensure_collection("Hero_JK")

    face_img = load_img("student_girl.png")
    hair_img = load_img("hair_strand.png")
    jk_img = load_img("uniform_jk_sailor.png")
    patch_img = load_img("sunrise_patch.png")

    mat_face = make_mat("Mat_Face", roughness=.68, sss=.08, tex_img=face_img)
    mat_skin = make_mat("Mat_Skin", (.855, .509, .356, 1.), roughness=.68, sss=.09)
    mat_hair = make_mat("Mat_Hair", roughness=0.62, tex_img=hair_img, double_sided=True)
    mat_jk_top = make_mat("Mat_JKSailorTop", roughness=0.72, tex_img=jk_img)
    mat_navy = make_mat("Mat_JKSkirtNavy", (.014, .022, .047, 1.), roughness=.74, double_sided=True)
    mat_cream = make_mat("Mat_JKCream", (0.96, 0.94, 0.90, 1.0), roughness=0.66)
    mat_crimson = make_mat("Mat_JKCrimson", (.54, .022, .061, 1.), roughness=.58)
    mat_sock = make_mat("Mat_SlouchSocks", (0.95, 0.94, 0.92, 1.0), roughness=0.82)
    mat_shoe = make_mat("Mat_JKSneaker", (0.95, 0.95, 0.96, 1.0), roughness=0.38)
    mat_sole = make_mat("Mat_JKSole", (0.85, 0.86, 0.88, 1.0), roughness=0.58)
    mat_bag = make_mat("Mat_CanvasBag", (.135, .071, .052, 1.), roughness=.82)
    mat_brass = make_mat("Mat_BrassClasp", (0.86, 0.68, 0.24, 1.0), roughness=0.25, metallic=0.85)
    mat_patch = make_mat("Mat_SunrisePatch", roughness=.82, tex_img=patch_img)

    root = bpy.data.objects.new("HeroRoot", None)
    link_obj(root, col)

    torso = bpy.data.objects.new("Torso", None)
    link_obj(torso, col)
    torso.parent = root
    torso.location = Vector((0.0, 0.0, 0.86))

    t_obj = new_mesh_obj("Torso_JKBlouse", col, mat_jk_top, parent=torso)
    bm = bmesh.new()
    rings = [
        ell_ring(-0.02, 0.132, 0.092, cy=0.0, segs=36, front_pinch=0.03),
        ell_ring(0.14, 0.118, 0.084, cy=0.004, segs=36, front_pinch=0.04),
        ell_ring(0.32, 0.148, 0.102, cy=0.008, segs=36, front_pinch=0.16),
        ell_ring(0.43, 0.154, 0.094, cy=0.002, segs=36, front_pinch=0.05),
        ell_ring(0.47, 0.140, 0.088, segs=36),
        ell_ring(0.49, 0.096, 0.073, segs=36),
        ell_ring(0.50, 0.064, 0.060, segs=36),
    ]
    loft_rings(bm, rings, cap_bottom=True, cap_top=True)
    bm.to_mesh(t_obj.data)
    bm.free()
    smooth_subsurf(t_obj, levels=1, apply_mod=True)
    _apply_cylindrical_uv(t_obj, -0.02, 0.50)

    neck = new_mesh_obj("Torso_Neck", col, mat_skin, parent=torso)
    nbm = bmesh.new()
    loft_rings(nbm, [ell_ring(0.43, 0.043, 0.043, cy=0.0, segs=24), ell_ring(.54, .040, .040, segs=24), ell_ring(.65, .038, .038, segs=24)])
    nbm.to_mesh(neck.data)
    nbm.free()
    smooth_subsurf(neck, levels=1, apply_mod=True)

    # Folded grosgrain ribbon. The tails follow the front of the blouse.
    bow = new_mesh_obj("Torso_Ribbon", col, mat_crimson, parent=torso, loc=(0., .124, .335))
    rbm = bmesh.new()
    loft_rings(rbm, [ell_ring(z, w, d, cy=.006, segs=10) for z, w, d in (
        (-.016, .012, .009), (0., .017, .014), (.016, .012, .009))])
    for side in (-1, 1):
        loops = []
        for x, y, z, height, depth in ((6, 3, 0, 9, 6), (19, 4, 2, 12, 10), (48, -2, 9, 24, 15),
                                        (67, -8, 11, 27, 10), (70, -11, 11, 24, 4)):
            section = []
            for k in range(12):
                angle = math.tau * k / 12
                fold = 4 * math.cos(3 * angle)
                section.append((side * x * .001, (y + depth * math.cos(angle) - fold) * .001,
                                (z + height * math.sin(angle)) * .001))
            loops.append(section)
        loft_rings(rbm, loops)
        loft_rings(rbm, [ell_ring(z, w, .005, cx=side*x, cy=y, segs=10) for x, y, z, w in (
            (.008, 0, 0, .008), (.019, .002, -.032, .014), (.025, .002, -.06, .012),
            (.035, -.004, -.09, .014), (.040, -.005, -.100 + side*.006, .015))])
    rbm.to_mesh(bow.data)
    rbm.free()
    smooth_subsurf(bow, levels=1)

    flap = new_mesh_obj("Torso_SailorFlap", col, mat_cream, parent=torso)
    fbm = bmesh.new()
    f_pts = [
        [(-0.155, -0.088, 0.48), (0.0, -0.098, 0.48), (0.155, -0.088, 0.48), (0.148, -0.072, 0.48), (-0.148, -0.072, 0.48)],
        [(-0.150, -0.106, 0.34), (0.0, -0.114, 0.34), (0.150, -0.106, 0.34), (0.140, -0.092, 0.34), (-0.140, -0.092, 0.34)],
    ]
    loft_rings(fbm, f_pts, cap_bottom=True, cap_top=True)
    fbm.to_mesh(flap.data)
    fbm.free()
    smooth_subsurf(flap, levels=1, apply_mod=True)

    build_sculpted_head(col, torso, (0.0, 0.0, 0.56), mat_face, mat_skin, mat_hair, variant="jk")

    for side in (-1.0, 1.0):
        arm = build_arm_and_hand(col, f"Arm{'L' if side < 0 else 'R'}", torso, side, (-side * 0.152, 0.0, 0.445), mat_navy, mat_skin, mat_cuff=mat_cream, cuff_h=0.055)
        for ci, dz in enumerate((-.398, -.418)):
            st = new_mesh_obj(f"Arm{'L' if side < 0 else 'R'}_Stripe_{ci}", col, mat_crimson, parent=arm)
            sbm = bmesh.new()
            # Turn the edges into the cuff instead of floating open cylinders.
            radius = .044 if ci == 0 else .043
            loft_rings(sbm, [ell_ring(dz + offset, r, r, cy=.016 + ci*.002, segs=24)
                             for offset, r in ((-.005, .036), (-.005, radius),
                                               (.005, radius), (.005, .036))],
                       cap_bottom=False, cap_top=False)
            sbm.to_mesh(st.data)
            sbm.free()
        # The rig adds arm roll at runtime. Leave ease at the pleats.
        clearance = Matrix.Rotation(side * (.055 if skinned else .145), 4, "Y")
        for part in arm.children:
            part.data.transform(clearance)

    bag = new_mesh_obj("Torso_Bag", col, mat_bag, parent=torso, loc=(0.012, -0.123, 0.155), rot=(0.02, 0.03, -0.04))
    bbm = bmesh.new()
    bmesh.ops.create_cube(bbm, size=1.0, matrix=Matrix.Diagonal((0.18, 0.089, 0.17, 1.0)))
    bbm.to_mesh(bag.data)
    bbm.free()
    bevel_auto(bag, width=0.012, segments=2)

    for side, label in ((-1, "L"), (1, "R")):
        strap = new_mesh_obj("Torso_Strap_" + label, col, mat_bag, parent=torso)
        sbm = bmesh.new()
        loft_rings(sbm, [ell_ring(z, .013, .006, side*x, y, 10) for x, y, z in (
            (.060, -.112, .19), (.073, -.111, .27), (.088, -.105, .37),
            (.084, -.086, .45), (.086, -.042, .48), (.086, .002, .48))])
        sbm.to_mesh(strap.data)
        sbm.free()
        smooth_subsurf(strap, levels=1)

    clasp = new_mesh_obj("Torso_BagClasp", col, mat_brass, parent=bag, loc=(0.0, -0.045, -0.01))
    clbm = bmesh.new()
    bmesh.ops.create_cube(clbm, size=1.0, matrix=Matrix.Diagonal((0.012, 0.032, 0.022, 1.0)))
    clbm.to_mesh(clasp.data)
    clbm.free()

    # Satchel flap, leather tabs and an embroidered sunrise on the rear panel.
    pocket = new_mesh_obj("Torso_BagFlap", col, mat_bag, parent=bag, loc=(0., -.046, .028))
    panel = bmesh.new()
    bmesh.ops.create_cube(panel, size=1., matrix=Matrix.Diagonal((.185, .021, .099, 1.)))
    panel.to_mesh(pocket.data)
    panel.free()
    bevel_auto(pocket, width=.009, segments=3)
    clasp.location = (0., -.054, -.025)
    bevel_auto(clasp, width=.003, segments=2)
    patch = new_mesh_obj("Torso_BagPatch", col, mat_patch, parent=bag, loc=(0., -.057, .031))
    disc = bmesh.new()
    loft_rings(disc, [[(.033 * math.cos(a), y, .033 * math.sin(a))
                       for a in (math.tau * k / 32 for k in range(32))] for y in (.002, -.002)])
    disc.to_mesh(patch.data)
    disc.free()
    uv = patch.data.uv_layers.new(name="UVMap").data
    for loop in patch.data.loops:
        co = patch.data.vertices[loop.vertex_index].co
        uv[loop.index].uv = (.5 + co.x / .067, .5 + co.z / .067)

    # Knife pleats: broad planar faces and a narrow recessed return. Extra
    # rows carry the knee-length hem through the thigh weight transition.
    skirt = new_mesh_obj("Skirt", col, mat_navy, parent=root, loc=(0., 0., .86))
    skbm = bmesh.new()
    sk_rings = []
    length = .37 if skinned else .29
    for z, radius, pleat in ((.06, .136, .001), (0., .153, .003), (-.064, .167, .006),
                              (-.133, .181, .009), (-.204, .194, .012), (-.259, .201, .014),
                              (-length + .012, .216, .016), (-length, .217, .016)):
        ring = []
        for i in range(22):
            for phase, height in ((0., .78), (.67, 1.), (.78, -.45), (.94, -.54)):
                a = math.tau * (i + phase) / 22
                r = radius + pleat * height
                depth = .77 + max(0., -z) / length * (.27 if skinned else .51)
                ring.append((r * math.cos(a), r * depth * math.sin(a), z))
        sk_rings.append(ring)
    # The final ring is the hem. Close it so the lining follows the same bones.
    loft_rings(skbm, sk_rings)
    skbm.to_mesh(skirt.data)
    skbm.free()

    for side in (-1.0, 1.0):
        lname = f"Leg{'L' if side < 0 else 'R'}"
        leg = bpy.data.objects.new(lname, None)
        link_obj(leg, col)
        leg.parent = root
        # Preserve the recessed pivot for part-based Blender authoring.
        pivot_drop = 0. if skinned else .115
        leg.location = Vector((-side * 0.078, 0.0, 0.86 - pivot_drop))

        skin_leg = new_mesh_obj(lname + "_Skin", col, mat_skin, parent=leg)
        lbm = bmesh.new()
        loft_rings(lbm, [
            ell_ring(-.095, .056, .052, segs=24),
            ell_ring(-.145, .064, .060, segs=24),
            ell_ring(-0.36, 0.056, 0.054, cy=0.004, segs=24),
            ell_ring(-0.56, 0.044, 0.044, cy=-0.002, segs=24),
            ell_ring(-0.62, 0.041, 0.041, cy=0.0, segs=24),
        ])
        lbm.to_mesh(skin_leg.data)
        lbm.free()
        smooth_subsurf(skin_leg, levels=1, apply_mod=True)

        socks = new_mesh_obj(lname + "_SlouchSocks", col, mat_sock, parent=leg)
        sbm = bmesh.new()
        sock_rings = []
        for zi in range(11):
            t = zi / 10.0
            zz = -0.56 - t * 0.22
            bump = 0.008 * math.sin(t * math.pi * 6.0)
            r = 0.046 + bump + 0.005 * (1.0 - t)
            sock_rings.append(ell_ring(zz, r, r, segs=22))
        loft_rings(sbm, sock_rings, cap_bottom=True, cap_top=True)
        sbm.to_mesh(socks.data)
        sbm.free()
        smooth_subsurf(socks, levels=1, apply_mod=True)

        shoe = new_mesh_obj(lname + "_Shoe", col, mat_shoe, parent=leg)
        sole = new_mesh_obj(lname + "_Sole", col, mat_sole, parent=leg)
        bm_sh, bm_so = bmesh.new(), bmesh.new()
        build_sneaker(bm_sh, bm_so, cx=0.0, z_sole=-0.86)
        bm_sh.to_mesh(shoe.data)
        bm_so.to_mesh(sole.data)
        bm_sh.free()
        bm_so.free()
        smooth_subsurf(shoe, levels=1, apply_mod=True)
        smooth_subsurf(sole, levels=1, apply_mod=True)

        for part in leg.children:
            part.location.z += pivot_drop

    if skinned:
        bind_student(col, .86)
        batch_student_meshes(col)
    out_glb = OUT_DIR / "hero_jk_girl.glb"
    bpy.ops.export_scene.gltf(filepath=str(out_glb), export_format="GLB", export_yup=True)
    print(f"Exported {out_glb}")


def _build_wheel(col, name, parent, loc, radius, width, mat_tire, mat_rim, mat_caliper=None):
    w_pivot = bpy.data.objects.new(name, None)
    link_obj(w_pivot, col)
    w_pivot.parent = parent
    w_pivot.location = Vector(loc)

    tire = new_mesh_obj(name + "_Tire", col, mat_tire, parent=w_pivot)
    tbm = bmesh.new()
    bmesh.ops.create_cone(
        tbm, cap_ends=True, cap_tris=False, segments=32,
        radius1=radius, radius2=radius, depth=width,
        matrix=Euler((0.0, math.pi * 0.5, 0.0)).to_matrix().to_4x4(),
    )
    tbm.to_mesh(tire.data)
    tbm.free()
    for p in tire.data.polygons:
        p.use_smooth = True

    rim = new_mesh_obj(name + "_Rim", col, mat_rim, parent=w_pivot)
    rbm = bmesh.new()
    bmesh.ops.create_cone(
        rbm, cap_ends=True, cap_tris=False, segments=24,
        radius1=radius * 0.64, radius2=radius * 0.64, depth=width + 0.015,
        matrix=Euler((0.0, math.pi * 0.5, 0.0)).to_matrix().to_4x4(),
    )
    rbm.to_mesh(rim.data)
    rbm.free()
    for p in rim.data.polygons:
        p.use_smooth = True

    if mat_caliper is not None:
        cal = new_mesh_obj(name + "_Caliper", col, mat_caliper, parent=w_pivot)
        cbm = bmesh.new()
        bmesh.ops.create_cube(cbm, size=1.0, matrix=Matrix.Translation((0.0, -radius * 0.38, 0.0)) @ Matrix.Diagonal((width * 0.65, radius * 0.28, radius * 0.36, 1.0)))
        cbm.to_mesh(cal.data)
        cbm.free()
    return w_pivot


def _add_plate_plane(col, parent, loc, rot_z, mat_plate):
    pl = new_mesh_obj("LicensePlate", col, mat_plate, parent=parent, loc=loc, rot=(0.0, 0.0, rot_z))
    pbm = bmesh.new()
    v0 = pbm.verts.new((-0.22, 0.0, -0.07))
    v1 = pbm.verts.new((0.22, 0.0, -0.07))
    v2 = pbm.verts.new((0.22, 0.0, 0.07))
    v3 = pbm.verts.new((-0.22, 0.0, 0.07))
    f = pbm.faces.new((v0, v1, v2, v3))
    uv = pbm.loops.layers.uv.new("UVMap")
    for lp, uc in zip(f.loops, ((0, 0), (1, 0), (1, 1), (0, 1))):
        lp[uv].uv = uc
    pbm.to_mesh(pl.data)
    pbm.free()


def _add_mirrors_and_exhaust(col, parent, half_w: float, mirror_y: float, mirror_z: float, exhaust_y: float, mat_paint, mat_alloy):
    mir = new_mesh_obj(parent.name + "_Mirrors", col, mat_paint, parent=parent)
    mbm = bmesh.new()
    for sx in (-1.0, 1.0):
        bmesh.ops.create_cube(mbm, size=1.0, matrix=Matrix.Translation((sx * (half_w + 0.08), mirror_y, mirror_z)) @ Matrix.Diagonal((0.16, 0.09, 0.07, 1.0)))
    mbm.to_mesh(mir.data)
    mbm.free()
    bevel_auto(mir, width=0.012, segments=2)

    ex = new_mesh_obj(parent.name + "_Exhaust", col, mat_alloy, parent=parent)
    ebm = bmesh.new()
    for sx in (-0.54, -0.44, 0.44, 0.54):
        bmesh.ops.create_cone(
            ebm, cap_ends=True, cap_tris=False, segments=14, radius1=0.042, radius2=0.042, depth=0.14,
            matrix=Matrix.Translation((sx, exhaust_y, 0.24)) @ Euler((math.pi * 0.5, 0.0, 0.0)).to_matrix().to_4x4(),
        )
    ebm.to_mesh(ex.data)
    ebm.free()


def build_campus_vehicles() -> None:
    """Export campus_vehicles.glb with 8 automotive-BEVEL clearcoat vehicles + BodyPaint slots."""
    clear_scene()
    col = ensure_collection("Vehicles")

    plate_img = load_img("license_plate.png")
    mat_plate = make_mat("Mat_Plate", roughness=0.35, tex_img=plate_img)
    mat_white_car = make_mat("BodyPaint_SuperGT", (0.94, 0.95, 0.98, 1.0), roughness=0.10, metallic=0.42, coat=1.0, coat_rough=0.05)
    mat_crimson_car = make_mat("BodyPaint_MuscleGT", (0.72, 0.08, 0.11, 1.0), roughness=0.12, metallic=0.48, coat=1.0, coat_rough=0.06)
    mat_ev_blue = make_mat("BodyPaint_CampusEV", (0.15, 0.42, 0.78, 1.0), roughness=0.18, metallic=0.32, coat=0.90, coat_rough=0.08)
    mat_bus_yellow = make_mat("BodyPaint_SchoolBus", (0.95, 0.72, 0.10, 1.0), roughness=0.22, metallic=0.22, coat=0.80, coat_rough=0.10)
    mat_mint = make_mat("BodyPaint_Scooter", (0.58, 0.90, 0.84, 1.0), roughness=0.16, metallic=0.28, coat=0.95, coat_rough=0.06)
    mat_bike_paint = make_mat("BodyPaint_SportBike", (0.94, 0.95, 0.98, 1.0), roughness=0.14, metallic=0.45, coat=1.0, coat_rough=0.06)
    mat_infernus = make_mat("BodyPaint_Infernus", (0.96, 0.24, 0.62, 1.0), roughness=0.09, metallic=0.58, coat=1.0, coat_rough=0.04)
    mat_cheetah = make_mat("BodyPaint_Cheetah", (0.10, 0.78, 0.86, 1.0), roughness=0.10, metallic=0.52, coat=1.0, coat_rough=0.05)
    mat_stripe_w = make_mat("Mat_WhiteTrim", (0.94, 0.95, 0.98, 1.0), roughness=0.14, metallic=0.30, coat=0.85)
    mat_carbon = make_mat("Mat_Carbon", (0.08, 0.09, 0.11, 1.0), roughness=0.32, metallic=0.25)
    mat_glass = make_mat("Mat_AutoGlass", (0.08, 0.14, 0.22, 1.0), roughness=0.05, metallic=0.22, alpha=0.72, coat=1.0, coat_rough=0.04)
    mat_tire = make_mat("Mat_Tire", (0.07, 0.07, 0.08, 1.0), roughness=0.86)
    mat_alloy = make_mat("Mat_Alloy", (0.80, 0.83, 0.88, 1.0), roughness=0.16, metallic=0.94)
    mat_caliper = make_mat("Mat_CaliperRed", (0.86, 0.10, 0.12, 1.0), roughness=0.32, metallic=0.45)
    mat_head = make_mat("Mat_Headlight", (1.0, 0.96, 0.88, 1.0), roughness=0.12, em=(1.0, 0.96, 0.88, 1.0), em_str=3.0)
    mat_tail = make_mat("Mat_Taillight", (0.95, 0.08, 0.10, 1.0), roughness=0.18, em=(1.0, 0.10, 0.12, 1.0), em_str=2.6)
    mat_siren_b = make_mat("Mat_BeaconBlue", (0.12, 0.56, 1.0, 1.0), roughness=0.18, em=(0.12, 0.56, 1.0, 1.0), em_str=2.8)
    mat_siren_r = make_mat("Mat_BeaconRed", (1.0, 0.14, 0.16, 1.0), roughness=0.18, em=(1.0, 0.14, 0.16, 1.0), em_str=2.8)

    # 1. Vehicle_SuperGT (Sleek Beveled White GT Coupe)
    gt = bpy.data.objects.new("Vehicle_SuperGT", None)
    link_obj(gt, col)
    body = new_mesh_obj("SuperGT_Body", col, mat_white_car, parent=gt)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((0.0, 0.0, 0.52)) @ Matrix.Diagonal((1.84, 4.24, 0.56, 1.0)))
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((0.0, -0.30, 0.96)) @ Matrix.Diagonal((1.42, 1.88, 0.42, 1.0)))
    bm.to_mesh(body.data)
    bm.free()
    bevel_auto(body, width=0.065, segments=3)

    cabin = new_mesh_obj("SuperGT_Glass", col, mat_glass, parent=gt)
    gbm = bmesh.new()
    bmesh.ops.create_cube(gbm, size=1.0, matrix=Matrix.Translation((0.0, -0.28, 0.95)) @ Matrix.Diagonal((1.45, 1.60, 0.32, 1.0)))
    gbm.to_mesh(cabin.data)
    gbm.free()
    bevel_auto(cabin, width=0.03, segments=2)

    trim = new_mesh_obj("SuperGT_Trim", col, mat_carbon, parent=gt)
    tbm = bmesh.new()
    bmesh.ops.create_cube(tbm, size=1.0, matrix=Matrix.Translation((0.0, 2.08, 0.22)) @ Matrix.Diagonal((1.82, 0.20, 0.06, 1.0)))
    bmesh.ops.create_cube(tbm, size=1.0, matrix=Matrix.Translation((0.0, -2.02, 1.02)) @ Matrix.Diagonal((1.68, 0.24, 0.04, 1.0)))
    for sx in (-0.62, 0.62):
        bmesh.ops.create_cube(tbm, size=1.0, matrix=Matrix.Translation((sx, -1.96, 0.90)) @ Matrix.Diagonal((0.05, 0.06, 0.22, 1.0)))
    bmesh.ops.create_cube(tbm, size=1.0, matrix=Matrix.Translation((0.0, 0.0, 0.22)) @ Matrix.Diagonal((1.86, 3.80, 0.06, 1.0)))
    tbm.to_mesh(trim.data)
    tbm.free()

    hl_obj = new_mesh_obj("SuperGT_Headlights", col, mat_head, parent=gt)
    hlbm = bmesh.new()
    for sx in (-0.66, 0.66):
        bmesh.ops.create_cube(hlbm, size=1.0, matrix=Matrix.Translation((sx, 2.11, 0.60)) @ Matrix.Diagonal((0.30, 0.06, 0.10, 1.0)))
    hlbm.to_mesh(hl_obj.data)
    hlbm.free()

    tl_obj = new_mesh_obj("SuperGT_Taillights", col, mat_tail, parent=gt)
    tlbm = bmesh.new()
    bmesh.ops.create_cube(tlbm, size=1.0, matrix=Matrix.Translation((0.0, -2.12, 0.66)) @ Matrix.Diagonal((1.58, 0.06, 0.10, 1.0)))
    tlbm.to_mesh(tl_obj.data)
    tlbm.free()
    _add_plate_plane(col, gt, (0.0, -2.14, 0.42), math.pi, mat_plate)
    _add_plate_plane(col, gt, (0.0, 2.14, 0.36), 0.0, mat_plate)
    _add_mirrors_and_exhaust(col, gt, 0.92, 0.52, 0.82, -2.10, mat_white_car, mat_alloy)
    for wn, wx, wy in (("Wheel_FL", -0.86, 1.32), ("Wheel_FR", 0.86, 1.32), ("Wheel_RL", -0.86, -1.28), ("Wheel_RR", 0.86, -1.28)):
        _build_wheel(col, wn, gt, (wx, wy, 0.34), 0.34, 0.24, mat_tire, mat_alloy, mat_caliper)

    # 2. Vehicle_MuscleGT (Crimson San Andreas Muscle Coupe w/ flush hood & stripes!)
    mg = bpy.data.objects.new("Vehicle_MuscleGT", None)
    link_obj(mg, col)
    mb = new_mesh_obj("MuscleGT_Body", col, mat_crimson_car, parent=mg)
    mbm = bmesh.new()
    bmesh.ops.create_cube(mbm, size=1.0, matrix=Matrix.Translation((0.0, 0.0, 0.56)) @ Matrix.Diagonal((1.88, 4.44, 0.60, 1.0)))
    bmesh.ops.create_cube(mbm, size=1.0, matrix=Matrix.Translation((0.0, -0.35, 1.06)) @ Matrix.Diagonal((1.50, 1.92, 0.44, 1.0)))
    mbm.to_mesh(mb.data)
    mbm.free()
    bevel_auto(mb, width=0.055, segments=3)

    mst = new_mesh_obj("MuscleGT_Stripes", col, mat_stripe_w, parent=mg)
    sbm = bmesh.new()
    for sx in (-0.22, 0.22):
        bmesh.ops.create_cube(sbm, size=1.0, matrix=Matrix.Translation((sx, 1.35, 0.865)) @ Matrix.Diagonal((0.18, 1.72, 0.025, 1.0)))
        bmesh.ops.create_cube(sbm, size=1.0, matrix=Matrix.Translation((sx, -1.72, 0.865)) @ Matrix.Diagonal((0.18, 0.90, 0.025, 1.0)))
    sbm.to_mesh(mst.data)
    sbm.free()

    mbl = new_mesh_obj("MuscleGT_Blower", col, mat_alloy, parent=mg)
    blbm = bmesh.new()
    bmesh.ops.create_cube(blbm, size=1.0, matrix=Matrix.Translation((0.0, 1.25, 0.94)) @ Matrix.Diagonal((0.40, 0.54, 0.16, 1.0)))
    bmesh.ops.create_cube(blbm, size=1.0, matrix=Matrix.Translation((0.0, 2.23, 0.36)) @ Matrix.Diagonal((1.90, 0.12, 0.14, 1.0)))
    bmesh.ops.create_cube(blbm, size=1.0, matrix=Matrix.Translation((0.0, -2.23, 0.36)) @ Matrix.Diagonal((1.90, 0.12, 0.14, 1.0)))
    blbm.to_mesh(mbl.data)
    blbm.free()

    mgl = new_mesh_obj("MuscleGT_Glass", col, mat_glass, parent=mg)
    glbm = bmesh.new()
    bmesh.ops.create_cube(glbm, size=1.0, matrix=Matrix.Translation((0.0, -0.35, 1.05)) @ Matrix.Diagonal((1.53, 1.62, 0.34, 1.0)))
    glbm.to_mesh(mgl.data)
    glbm.free()

    mhl = new_mesh_obj("MuscleGT_Lights", col, mat_head, parent=mg)
    hlm = bmesh.new()
    for sx in (-0.72, -0.52, 0.52, 0.72):
        bmesh.ops.create_cube(hlm, size=1.0, matrix=Matrix.Translation((sx, 2.22, 0.60)) @ Matrix.Diagonal((0.14, 0.06, 0.12, 1.0)))
    hlm.to_mesh(mhl.data)
    hlm.free()
    _add_plate_plane(col, mg, (0.0, -2.24, 0.52), math.pi, mat_plate)
    for wn, wx, wy in (("Wheel_FL", -0.88, 1.42), ("Wheel_FR", 0.88, 1.42), ("Wheel_RL", -0.88, -1.38), ("Wheel_RR", 0.88, -1.38)):
        _build_wheel(col, wn, mg, (wx, wy, 0.36), 0.36, 0.28, mat_tire, mat_alloy, mat_caliper)

    # 3. Vehicle_CampusEV (Crisp Beveled Patrol Shuttle EV)
    ev = bpy.data.objects.new("Vehicle_CampusEV", None)
    link_obj(ev, col)
    ev_body = new_mesh_obj("CampusEV_Body", col, mat_ev_blue, parent=ev)
    ebm = bmesh.new()
    bmesh.ops.create_cube(ebm, size=1.0, matrix=Matrix.Translation((0.0, 0.0, 0.42)) @ Matrix.Diagonal((1.42, 3.35, 0.44, 1.0)))
    bmesh.ops.create_cube(ebm, size=1.0, matrix=Matrix.Translation((0.0, 1.32, 0.76)) @ Matrix.Diagonal((1.38, 0.64, 0.44, 1.0)))
    ebm.to_mesh(ev_body.data)
    ebm.free()
    bevel_auto(ev_body, width=0.04, segments=2)

    ev_seats = new_mesh_obj("CampusEV_Seats", col, mat_carbon, parent=ev)
    st_bm = bmesh.new()
    for sy in (-0.65, 0.35):
        bmesh.ops.create_cube(st_bm, size=1.0, matrix=Matrix.Translation((0.0, sy, 0.78)) @ Matrix.Diagonal((1.12, 0.46, 0.16, 1.0)))
        bmesh.ops.create_cube(st_bm, size=1.0, matrix=Matrix.Translation((0.0, sy - 0.18, 1.06)) @ Matrix.Diagonal((1.12, 0.12, 0.46, 1.0)))
    st_bm.to_mesh(ev_seats.data)
    st_bm.free()

    ev_roof = new_mesh_obj("CampusEV_Roof", col, mat_stripe_w, parent=ev)
    rbm = bmesh.new()
    bmesh.ops.create_cube(rbm, size=1.0, matrix=Matrix.Translation((0.0, -0.10, 1.84)) @ Matrix.Diagonal((1.38, 2.75, 0.08, 1.0)))
    for sx in (-0.62, 0.62):
        for sy in (-1.30, 0.0, 1.15):
            bmesh.ops.create_cube(rbm, size=1.0, matrix=Matrix.Translation((sx, sy, 1.24)) @ Matrix.Diagonal((0.05, 0.05, 1.18, 1.0)))
    rbm.to_mesh(ev_roof.data)
    rbm.free()

    ev_gl = new_mesh_obj("CampusEV_Windshield", col, mat_glass, parent=ev)
    egbm = bmesh.new()
    bmesh.ops.create_cube(egbm, size=1.0, matrix=Matrix.Translation((0.0, 1.15, 1.38)) @ Euler((-0.14, 0, 0)).to_matrix().to_4x4() @ Matrix.Diagonal((1.22, 0.04, 0.76, 1.0)))
    egbm.to_mesh(ev_gl.data)
    egbm.free()

    ev_bb = new_mesh_obj("CampusEV_BeaconB", col, mat_siren_b, parent=ev)
    bbm = bmesh.new()
    bmesh.ops.create_cube(bbm, size=1.0, matrix=Matrix.Translation((-0.24, 0.75, 1.93)) @ Matrix.Diagonal((0.40, 0.16, 0.09, 1.0)))
    bbm.to_mesh(ev_bb.data)
    bbm.free()
    ev_br = new_mesh_obj("CampusEV_BeaconR", col, mat_siren_r, parent=ev)
    brm = bmesh.new()
    bmesh.ops.create_cube(brm, size=1.0, matrix=Matrix.Translation((0.24, 0.75, 1.93)) @ Matrix.Diagonal((0.40, 0.16, 0.09, 1.0)))
    brm.to_mesh(ev_br.data)
    brm.free()
    for wn, wx, wy in (("Wheel_FL", -0.68, 1.12), ("Wheel_FR", 0.68, 1.12), ("Wheel_RL", -0.68, -1.12), ("Wheel_RR", 0.68, -1.12)):
        _build_wheel(col, wn, ev, (wx, wy, 0.26), 0.26, 0.18, mat_tire, mat_alloy)

    # 4. Vehicle_SchoolBus (Flush Beveled Yellow/Navy Languang Minibus)
    sb = bpy.data.objects.new("Vehicle_SchoolBus", None)
    link_obj(sb, col)
    sbb = new_mesh_obj("SchoolBus_Body", col, mat_bus_yellow, parent=sb)
    sbbm = bmesh.new()
    bmesh.ops.create_cube(sbbm, size=1.0, matrix=Matrix.Translation((0.0, 0.0, 1.32)) @ Matrix.Diagonal((2.16, 5.85, 1.98, 1.0)))
    sbbm.to_mesh(sbb.data)
    sbbm.free()
    bevel_auto(sbb, width=0.08, segments=3)

    sb_gl = new_mesh_obj("SchoolBus_Glass", col, mat_glass, parent=sb)
    sgl = bmesh.new()
    bmesh.ops.create_cube(sgl, size=1.0, matrix=Matrix.Translation((0.0, 2.91, 1.56)) @ Matrix.Diagonal((1.92, 0.06, 0.86, 1.0)))
    bmesh.ops.create_cube(sgl, size=1.0, matrix=Matrix.Translation((0.0, -0.10, 1.58)) @ Matrix.Diagonal((2.18, 4.88, 0.76, 1.0)))
    sgl.to_mesh(sb_gl.data)
    sgl.free()

    sb_ac = new_mesh_obj("SchoolBus_Trim", col, mat_carbon, parent=sb)
    sac = bmesh.new()
    bmesh.ops.create_cube(sac, size=1.0, matrix=Matrix.Translation((0.0, -0.40, 2.40)) @ Matrix.Diagonal((1.35, 2.15, 0.22, 1.0)))
    bmesh.ops.create_cube(sac, size=1.0, matrix=Matrix.Translation((0.0, 2.94, 0.42)) @ Matrix.Diagonal((2.14, 0.12, 0.20, 1.0)))
    sac.to_mesh(sb_ac.data)
    sac.free()
    _add_plate_plane(col, sb, (0.0, -2.94, 0.56), math.pi, mat_plate)
    for wn, wx, wy in (("Wheel_FL", -0.96, 1.88), ("Wheel_FR", 0.96, 1.88), ("Wheel_RL", -0.96, -1.78), ("Wheel_RR", 0.96, -1.78)):
        _build_wheel(col, wn, sb, (wx, wy, 0.44), 0.44, 0.26, mat_tire, mat_alloy)

    # 5. Vehicle_Scooter (Crisp Beveled Mint Campus Electric Moped)
    sc_v = bpy.data.objects.new("Vehicle_Scooter", None)
    link_obj(sc_v, col)
    sc_b = new_mesh_obj("Scooter_Body", col, mat_mint, parent=sc_v)
    scbm = bmesh.new()
    bmesh.ops.create_cube(scbm, size=1.0, matrix=Matrix.Translation((0.0, 0.02, 0.28)) @ Matrix.Diagonal((0.38, 0.95, 0.14, 1.0)))
    bmesh.ops.create_cube(scbm, size=1.0, matrix=Matrix.Translation((0.0, 0.52, 0.62)) @ Euler((-0.25, 0, 0)).to_matrix().to_4x4() @ Matrix.Diagonal((0.36, 0.22, 0.68, 1.0)))
    bmesh.ops.create_cube(scbm, size=1.0, matrix=Matrix.Translation((0.0, -0.36, 0.54)) @ Matrix.Diagonal((0.38, 0.66, 0.36, 1.0)))
    scbm.to_mesh(sc_b.data)
    scbm.free()
    bevel_auto(sc_b, width=0.035, segments=2)

    sc_st = new_mesh_obj("Scooter_SeatAndBars", col, mat_carbon, parent=sc_v)
    stbm = bmesh.new()
    bmesh.ops.create_cube(stbm, size=1.0, matrix=Matrix.Translation((0.0, -0.25, 0.78)) @ Matrix.Diagonal((0.28, 0.56, 0.10, 1.0)))
    bmesh.ops.create_cube(stbm, size=1.0, matrix=Matrix.Translation((0.0, 0.44, 1.00)) @ Matrix.Diagonal((0.58, 0.05, 0.05, 1.0)))
    bmesh.ops.create_cube(stbm, size=1.0, matrix=Matrix.Translation((0.0, -0.68, 0.92)) @ Matrix.Diagonal((0.32, 0.32, 0.28, 1.0)))
    stbm.to_mesh(sc_st.data)
    stbm.free()

    sc_hl = new_mesh_obj("Scooter_Headlight", col, mat_head, parent=sc_v)
    shl = bmesh.new()
    bmesh.ops.create_uvsphere(shl, u_segments=14, v_segments=10, radius=0.085, matrix=Matrix.Translation((0.0, 0.60, 0.80)))
    shl.to_mesh(sc_hl.data)
    shl.free()
    _build_wheel(col, "Wheel_FL", sc_v, (0.0, 0.62, 0.24), 0.24, 0.11, mat_tire, mat_alloy)
    _build_wheel(col, "Wheel_RL", sc_v, (0.0, -0.58, 0.24), 0.24, 0.11, mat_tire, mat_alloy)

    # 6. Vehicle_SportBike
    bk = bpy.data.objects.new("Vehicle_SportBike", None)
    link_obj(bk, col)
    bk_fr = new_mesh_obj("SportBike_Frame", col, mat_bike_paint, parent=bk)
    fbm = bmesh.new()
    tubes = [
        ((0.0, -0.52, 0.34), (0.0, -0.10, 0.84), 0.020),
        ((0.0, -0.10, 0.84), (0.0, 0.44, 0.78), 0.022),
        ((0.0, 0.44, 0.78), (0.0, 0.0, 0.36), 0.024),
        ((0.0, 0.0, 0.36), (0.0, -0.52, 0.34), 0.018),
        ((0.0, 0.42, 0.92), (0.0, 0.56, 0.34), 0.020),
        ((-0.24, 0.44, 0.96), (0.24, 0.44, 0.96), 0.016),
    ]
    for p0, p1, rad in tubes:
        v0, v1 = Vector(p0), Vector(p1)
        mid = (v0 + v1) * 0.5
        d = v1 - v0
        q = d.normalized().to_track_quat("Z", "Y").to_matrix().to_4x4()
        bmesh.ops.create_cone(fbm, cap_ends=True, cap_tris=False, segments=12, radius1=rad, radius2=rad, depth=d.length, matrix=Matrix.Translation(mid) @ q)
    fbm.to_mesh(bk_fr.data)
    fbm.free()
    for p in bk_fr.data.polygons:
        p.use_smooth = True

    bk_seat = new_mesh_obj("SportBike_Saddle", col, mat_carbon, parent=bk)
    sbm = bmesh.new()
    bmesh.ops.create_cube(sbm, size=1.0, matrix=Matrix.Translation((0.0, -0.12, 0.90)) @ Matrix.Diagonal((0.14, 0.26, 0.05, 1.0)))
    sbm.to_mesh(bk_seat.data)
    sbm.free()
    bevel_auto(bk_seat, width=0.015, segments=2)
    _build_wheel(col, "Wheel_FL", bk, (0.0, 0.56, 0.34), 0.34, 0.05, mat_tire, mat_alloy)
    _build_wheel(col, "Wheel_RL", bk, (0.0, -0.52, 0.34), 0.34, 0.05, mat_tire, mat_alloy)

    # 7. Vehicle_Infernus (Vice City 1986 Wedge Supercar w/ low nose & tall rear wing)
    inf = bpy.data.objects.new("Vehicle_Infernus", None)
    link_obj(inf, col)
    ib = new_mesh_obj("Infernus_Body", col, mat_infernus, parent=inf)
    ibm = bmesh.new()
    bmesh.ops.create_cube(ibm, size=1.0, matrix=Matrix.Translation((0.0, 0.0, 0.48)) @ Matrix.Diagonal((1.94, 4.38, 0.48, 1.0)))
    bmesh.ops.create_cube(ibm, size=1.0, matrix=Matrix.Translation((0.0, 1.25, 0.42)) @ Euler((-0.14, 0.0, 0.0)).to_matrix().to_4x4() @ Matrix.Diagonal((1.88, 1.75, 0.28, 1.0)))
    bmesh.ops.create_cube(ibm, size=1.0, matrix=Matrix.Translation((0.0, -0.18, 0.88)) @ Matrix.Diagonal((1.48, 1.98, 0.36, 1.0)))
    ibm.to_mesh(ib.data)
    ibm.free()
    bevel_auto(ib, width=0.055, segments=3)

    igl = new_mesh_obj("Infernus_Glass", col, mat_glass, parent=inf)
    igbm = bmesh.new()
    bmesh.ops.create_cube(igbm, size=1.0, matrix=Matrix.Translation((0.0, -0.14, 0.88)) @ Matrix.Diagonal((1.51, 1.66, 0.26, 1.0)))
    igbm.to_mesh(igl.data)
    igbm.free()
    bevel_auto(igl, width=0.025, segments=2)

    itr = new_mesh_obj("Infernus_Aero", col, mat_carbon, parent=inf)
    itbm = bmesh.new()
    bmesh.ops.create_cube(itbm, size=1.0, matrix=Matrix.Translation((0.0, -2.06, 1.08)) @ Matrix.Diagonal((1.90, 0.30, 0.05, 1.0)))
    for sx in (-0.72, 0.72):
        bmesh.ops.create_cube(itbm, size=1.0, matrix=Matrix.Translation((sx, -1.96, 0.88)) @ Matrix.Diagonal((0.06, 0.14, 0.36, 1.0)))
    bmesh.ops.create_cube(itbm, size=1.0, matrix=Matrix.Translation((0.0, 2.16, 0.22)) @ Matrix.Diagonal((1.92, 0.24, 0.06, 1.0)))
    itbm.to_mesh(itr.data)
    itbm.free()

    ihl = new_mesh_obj("Infernus_Lights", col, mat_head, parent=inf)
    ihbm = bmesh.new()
    for sx in (-0.68, 0.68):
        bmesh.ops.create_cube(ihbm, size=1.0, matrix=Matrix.Translation((sx, 2.15, 0.50)) @ Matrix.Diagonal((0.36, 0.06, 0.09, 1.0)))
    ihbm.to_mesh(ihl.data)
    ihbm.free()
    itl = new_mesh_obj("Infernus_Taillights", col, mat_tail, parent=inf)
    itlm = bmesh.new()
    bmesh.ops.create_cube(itlm, size=1.0, matrix=Matrix.Translation((0.0, -2.18, 0.56)) @ Matrix.Diagonal((1.68, 0.06, 0.09, 1.0)))
    itlm.to_mesh(itl.data)
    itlm.free()
    _add_plate_plane(col, inf, (0.0, -2.20, 0.38), math.pi, mat_plate)
    _add_mirrors_and_exhaust(col, inf, 0.96, 0.54, 0.76, -2.14, mat_infernus, mat_alloy)
    for wn, wx, wy in (("Wheel_FL", -0.90, 1.38), ("Wheel_FR", 0.90, 1.38), ("Wheel_RL", -0.90, -1.32), ("Wheel_RR", 0.90, -1.32)):
        _build_wheel(col, wn, inf, (wx, wy, 0.35), 0.35, 0.26, mat_tire, mat_alloy, mat_caliper)

    # 8. Vehicle_Cheetah (Vice City Classic Widebody Twin-Round-Light Berlinetta)
    ch = bpy.data.objects.new("Vehicle_Cheetah", None)
    link_obj(ch, col)
    chb = new_mesh_obj("Cheetah_Body", col, mat_cheetah, parent=ch)
    chbm = bmesh.new()
    bmesh.ops.create_cube(chbm, size=1.0, matrix=Matrix.Translation((0.0, 0.0, 0.50)) @ Matrix.Diagonal((1.96, 4.30, 0.50, 1.0)))
    bmesh.ops.create_cube(chbm, size=1.0, matrix=Matrix.Translation((0.0, -0.22, 0.90)) @ Matrix.Diagonal((1.46, 1.84, 0.38, 1.0)))
    chbm.to_mesh(chb.data)
    chbm.free()
    bevel_auto(chb, width=0.06, segments=3)

    chgl = new_mesh_obj("Cheetah_Glass", col, mat_glass, parent=ch)
    chgm = bmesh.new()
    bmesh.ops.create_cube(chgm, size=1.0, matrix=Matrix.Translation((0.0, -0.20, 0.90)) @ Matrix.Diagonal((1.49, 1.56, 0.28, 1.0)))
    chgm.to_mesh(chgl.data)
    chgm.free()

    chtr = new_mesh_obj("Cheetah_Strakes", col, mat_carbon, parent=ch)
    chtm = bmesh.new()
    for sx in (-0.98, 0.98):
        for sz in (0.40, 0.48, 0.56):
            bmesh.ops.create_cube(chtm, size=1.0, matrix=Matrix.Translation((sx, -0.35, sz)) @ Matrix.Diagonal((0.04, 1.55, 0.03, 1.0)))
    chtm.to_mesh(chtr.data)
    chtm.free()

    chhl = new_mesh_obj("Cheetah_Lights", col, mat_head, parent=ch)
    chhm = bmesh.new()
    for sx in (-0.76, -0.58, 0.58, 0.76):
        bmesh.ops.create_cone(
            chhm, cap_ends=True, cap_tris=False, segments=14, radius1=0.075, radius2=0.075, depth=0.06,
            matrix=Matrix.Translation((sx, 2.13, 0.54)) @ Euler((math.pi * 0.5, 0.0, 0.0)).to_matrix().to_4x4(),
        )
    chhm.to_mesh(chhl.data)
    chhm.free()
    chtl = new_mesh_obj("Cheetah_Taillights", col, mat_tail, parent=ch)
    chtlm = bmesh.new()
    bmesh.ops.create_cube(chtlm, size=1.0, matrix=Matrix.Translation((0.0, -2.14, 0.56)) @ Matrix.Diagonal((1.72, 0.05, 0.11, 1.0)))
    chtlm.to_mesh(chtl.data)
    chtlm.free()
    _add_plate_plane(col, ch, (0.0, -2.16, 0.38), math.pi, mat_plate)
    _add_mirrors_and_exhaust(col, ch, 0.97, 0.50, 0.78, -2.10, mat_cheetah, mat_alloy)
    for wn, wx, wy in (("Wheel_FL", -0.92, 1.34), ("Wheel_FR", 0.92, 1.34), ("Wheel_RL", -0.92, -1.30), ("Wheel_RR", 0.92, -1.30)):
        _build_wheel(col, wn, ch, (wx, wy, 0.34), 0.34, 0.26, mat_tire, mat_alloy, mat_caliper)

    out_glb = OUT_DIR / "campus_vehicles.glb"
    bpy.ops.export_scene.gltf(filepath=str(out_glb), export_format="GLB", export_yup=True)
    print(f"Exported {out_glb} (8 automotive-beveled clearcoat vehicles)")


def _setup_studio_world(sc):
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 96
    sc.cycles.use_denoising = True
    sc.cycles.denoiser = "OPENIMAGEDENOISE"
    sc.render.resolution_x = 1600
    sc.render.resolution_y = 900
    sc.render.image_settings.file_format = "JPEG"
    sc.render.image_settings.quality = 94
    sc.view_settings.view_transform = "AgX"

    w = bpy.data.worlds.new("Studio")
    sc.world = w
    w.use_nodes = True
    nt = w.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputWorld")
    bg = nt.nodes.new("ShaderNodeBackground")
    bg.inputs["Color"].default_value = (0.58, 0.68, 0.82, 1.0)
    bg.inputs["Strength"].default_value = 0.78
    nt.links.new(bg.outputs["Background"], out.inputs["Surface"])

    bpy.ops.mesh.primitive_plane_add(size=40.0, location=(0, 0, 0))
    fl = bpy.context.active_object
    fl.data.materials.append(make_mat("StudioFloor", (0.76, 0.78, 0.82, 1.0), roughness=0.42))

    sun_d = bpy.data.lights.new("KeySun", "SUN")
    sun_d.energy = 3.2
    sun_d.angle = math.radians(5.0)
    sun_d.color = (1.0, 0.96, 0.90)
    sun_o = bpy.data.objects.new("KeySun", sun_d)
    sc.collection.objects.link(sun_o)
    sun_o.rotation_euler = Euler((math.radians(48), 0.0, math.radians(-28)))

    rim_d = bpy.data.lights.new("RimLight", "AREA")
    rim_d.energy = 320.0
    rim_d.size = 4.2
    rim_d.color = (0.78, 0.88, 1.0)
    rim_o = bpy.data.objects.new("RimLight", rim_d)
    sc.collection.objects.link(rim_o)
    rim_o.location = Vector((0.0, -4.5, 2.8))
    rim_o.rotation_euler = Euler((math.radians(-68), 0.0, 0.0))


def _imp_glb(fname, offset, rot_z=0.0):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(OUT_DIR / fname))
    for o in bpy.data.objects:
        if o not in before and o.parent is None:
            o.location += Vector(offset)
            o.rotation_euler.z += rot_z


def render_showcases() -> None:
    clear_scene()
    sc = bpy.context.scene
    _setup_studio_world(sc)
    _imp_glb("hero_languang_girl.glb", (-1.18, 0.16, 0.0), rot_z=0.14)
    _imp_glb("hero_jk_girl.glb", (-0.38, 0.24, 0.0), rot_z=-0.04)
    _imp_glb("hero_boy_uniform.glb", (0.42, 0.18, 0.0), rot_z=-0.10)
    _imp_glb("hero_vice_tommy.glb", (1.22, 0.14, 0.0), rot_z=-0.18)

    # Full head-to-shoe 4-hero lineup framing!
    cam_d = bpy.data.cameras.new("ShowcaseCam")
    cam_d.lens = 40.0
    cam_o = bpy.data.objects.new("ShowcaseCam", cam_d)
    sc.collection.objects.link(cam_o)
    cam_o.location = Vector((0.0, 5.10, 0.96))
    cam_o.rotation_euler = (Vector((0.0, 0.18, 0.88)) - cam_o.location).normalized().to_track_quat("-Z", "Y").to_euler()
    sc.camera = cam_o
    sc.render.filepath = str(OUT_DIR / "cycles_characters_showcase.jpg")
    bpy.ops.render.render(write_still=True)

    # Clean dual-hero head & shoulders portrait proof
    cam_d.lens = 68.0
    cam_o.location = Vector((-0.78, 2.30, 1.38))
    cam_o.rotation_euler = (Vector((-0.78, 0.20, 1.36)) - cam_o.location).normalized().to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = str(OUT_DIR / "cycles_character_closeup.jpg")
    bpy.ops.render.render(write_still=True)

    # 8 Vehicles Showcase (including Vice City Infernus & Cheetah)
    clear_scene()
    sc2 = bpy.context.scene
    _setup_studio_world(sc2)
    bpy.ops.import_scene.gltf(filepath=str(OUT_DIR / "campus_vehicles.glb"))
    layout_v = {
        "Vehicle_SuperGT":    ((-4.2, 1.6, 0.0), -0.45),
        "Vehicle_Infernus":   ((-1.4, 1.6, 0.0), -0.42),
        "Vehicle_Cheetah":    ((1.4,  1.6, 0.0), -0.40),
        "Vehicle_MuscleGT":   ((4.2,  1.5, 0.0), -0.38),
        "Vehicle_CampusEV":   ((-3.8, -4.4, 0.0), -0.46),
        "Vehicle_SchoolBus":  ((0.0,  -4.8, 0.0), -0.40),
        "Vehicle_Scooter":    ((3.0,  -3.6, 0.0), -0.44),
        "Vehicle_SportBike":  ((4.4,  -3.6, 0.0), -0.44),
    }
    for o in bpy.data.objects:
        if o.name in layout_v:
            loc, rz = layout_v[o.name]
            o.location = Vector(loc)
            o.rotation_euler.z = rz

    cam2_d = bpy.data.cameras.new("VehCam")
    cam2_d.lens = 34.0
    cam2 = bpy.data.objects.new("VehCam", cam2_d)
    sc2.collection.objects.link(cam2)
    cam2.location = Vector((7.6, 9.2, 4.4))
    cam2.rotation_euler = (Vector((0.0, -1.2, 0.7)) - cam2.location).normalized().to_track_quat("-Z", "Y").to_euler()
    sc2.camera = cam2
    sc2.render.filepath = str(OUT_DIR / "cycles_vehicles_showcase.jpg")
    bpy.ops.render.render(write_still=True)


def main() -> None:
    build_languang_uniform_person(is_boy=False, is_tommy=False)
    build_hero_jk_girl(skinned=True)
    build_languang_uniform_person(is_boy=True, is_tommy=False)
    build_languang_uniform_person(is_boy=True, is_tommy=True)
    build_campus_vehicles()
    if os.getenv("CAMPUS_TEST_BUILD") != "1" and os.getenv("CAMPUS_GAMEPLAY_MEDIA") != "1":
        render_showcases()


if __name__ == "__main__":
    main()
