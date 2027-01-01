"""Languang Campus v5.0.0 Polished 5x-Precision Heroes & 6 Automotive-Beveled GTA Vehicles (Blender 4.2).

Fixes from Round-1 Visual Audit:
  1. Seamless organic A-pose shoulder/hip sockets, flush bridged wrists/hands, textured cylindrical track pants (zero floating sticks!).
  2. Snug Hair_Crown + continuous overlapping scalloped curtain fringe + inward-curving temple locks + plush HairBack (zero spiky comb teeth!).
  3. Expressive mid-head eyes (face_girl.png 2048px) + thin wire-frame glasses aligned right around eyes + proud 3D JK crimson bow & bag charm.
  4. Automotive BEVEL geometry (NO single-cube Subsurf shrinkage!) across all 6 GTA vehicles + crisp SuperGT aero silhouette.
  5. Full head-to-shoe studio showcase framing + clean 68mm dual-hero close-up portrait proof.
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


def _apply_hair_uv(obj):
    mesh = obj.data
    if not mesh.uv_layers:
        mesh.uv_layers.new(name="UVMap")
    uv = mesh.uv_layers.active.data
    verts = mesh.vertices
    for poly in mesh.polygons:
        for li in poly.loop_indices:
            co = verts[mesh.loops[li].vertex_index].co
            u = (math.atan2(co.x, co.y) / (2.0 * math.pi) + 0.5) % 1.0
            v = max(0.02, min(0.98, 0.50 + co.z * 2.2))
            uv[li].uv = (u, v)


def _apply_cylindrical_uv(obj, z_min, z_max):
    mesh = obj.data
    if not mesh.uv_layers:
        mesh.uv_layers.new(name="UVMap")
    uv = mesh.uv_layers.active.data
    verts = mesh.vertices
    dz = max(0.001, z_max - z_min)
    for poly in mesh.polygons:
        for li in poly.loop_indices:
            co = verts[mesh.loops[li].vertex_index].co
            u = 0.50 - math.atan2(co.x, co.y) / (2.0 * math.pi)
            v = max(0.01, min(0.99, (co.z - z_min) / dz))
            uv[li].uv = (u, v)


def build_sculpted_head(col, parent_torso, loc_on_torso, mat_face, mat_skin, mat_hair, variant="languang"):
    head = bpy.data.objects.new("Head", None)
    link_obj(head, col)
    head.parent = parent_torso
    head.location = Vector(loc_on_torso)

    # Match the projected student complexion to the cheekbones and eye sockets.
    face_obj = new_mesh_obj("Head_Face", col, mat_face, parent=head, loc=(0.0, 0.0, 0.115))
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=48, v_segments=32, radius=0.100 if variant != "boy" else 0.097)
    for v in bm.verts:
        x, y, z = v.co.x, v.co.y, v.co.z
        z *= 1.12
        if variant == "boy":
            x *= 1.03
        if z < 0.0:
            t = min(1.0, -z / 0.12)
            x *= 1.0 - (0.20 if variant == "boy" else 0.21) * (t ** 1.35)
            y *= 1.0 - 0.22 * (t ** 1.40)
            if y > 0.02 and t > 0.45:
                y += 0.011 * (t - 0.45) * math.exp(-((x / 0.04) ** 2))
        if y > 0.04:
            nose_bump = math.exp(-((x / 0.013) ** 2) - (((z + 0.016) / 0.022) ** 2))
            bridge = math.exp(-(x/.010)**2 - ((z+.002)/.033)**2)
            socket = math.exp(-((abs(x)-.031)/.019)**2 - ((z+.006)/.010)**2)
            brow = math.exp(-((abs(x)-.033)/.023)**2 - ((z-.010)/.008)**2)
            lips = math.exp(-(x/.023)**2 - ((z+.055)/.006)**2)
            y += .016*nose_bump + .005*bridge - .004*socket + .003*brow + .004*lips
            cheek_bump = math.exp(-(((abs(x) - 0.048) / 0.032) ** 2) - (((z + 0.028) / 0.028) ** 2))
            y += 0.008 * cheek_bump
        v.co = Vector((x, y, z))
    bm.to_mesh(face_obj.data)
    bm.free()

    mesh = face_obj.data
    if not mesh.uv_layers:
        mesh.uv_layers.new(name="UVMap")
    uv = mesh.uv_layers.active.data
    verts = mesh.vertices
    for poly in mesh.polygons:
        for li in poly.loop_indices:
            co = verts[mesh.loops[li].vertex_index].co
            if co.y >= -0.015:
                u = max(0.03, min(0.97, 0.50 - co.x / 0.205))
                vv = max(0.03, min(0.97, 0.505 + co.z / 0.220))
            else:
                u, vv = 0.06, 0.08
            uv[li].uv = (u, vv)
    smooth_subsurf(face_obj, levels=2, apply_mod=True)

    # Ears nestled gently inside cheek side
    for side in (-1.0, 1.0):
        ear = new_mesh_obj(f"Ear_{'L' if side < 0 else 'R'}", col, mat_skin, parent=head, loc=(side * 0.095, -0.004, 0.098), rot=(0.0, side * 0.16, -side * 0.22))
        ebm = bmesh.new()
        bmesh.ops.create_uvsphere(ebm, u_segments=14, v_segments=10, radius=0.020)
        for v in ebm.verts:
            v.co.x *= 0.40
            v.co.z *= 1.30
        ebm.to_mesh(ear.data)
        ebm.free()
        smooth_subsurf(ear, levels=1, apply_mod=True)

    # 2. Snug Hair Crown Dome wrapping skull smoothly (zero halo gap!)
    hair_cap = new_mesh_obj("Hair_Crown", col, mat_hair, parent=head, loc=(0.0, -0.004, 0.120))
    hbm = bmesh.new()
    bmesh.ops.create_uvsphere(hbm, u_segments=42, v_segments=28, radius=0.105 if variant != "boy" else 0.102)
    to_del = []
    for v in hbm.verts:
        x, y, z = v.co.x, v.co.y, v.co.z
        z *= 1.11
        if y > 0.016 and z < 0.056:
            to_del.append(v)
        else:
            v.co = Vector((x, y - 0.003, z))
    bmesh.ops.delete(hbm, geom=to_del, context="VERTS")
    hbm.to_mesh(hair_cap.data)
    hbm.free()
    _apply_hair_uv(hair_cap)
    smooth_subsurf(hair_cap, levels=2, apply_mod=True)

    # 3. Continuous Sculpted Dome-Hugging Forehead Fringe Curtain (rounded crown, zero flat hat!)
    fringe = new_mesh_obj("Hair_Fringe", col, mat_hair, parent=head)
    fbm = bmesh.new()
    n_u = 28
    top_rings = []
    # Match ellipsoid skull radii at each height so hair flows smoothly out of rounded crown!
    for vi, (z_off, rad_xy, rad_f) in enumerate(((0.228, 0.044, 0.044), (0.200, 0.088, 0.090), (0.162, 0.109, 0.112), (0.126, 0.108, 0.110))):
        row = []
        for ui in range(n_u):
            t = (ui / (n_u - 1)) * 2.0 - 1.0  # -1..+1 left-to-right temple
            ang = t * 1.22
            x = math.sin(ang) * rad_xy
            y = math.cos(ang) * rad_f
            scallop = 0.009 * math.sin(ui * 1.9) if vi == 3 else 0.0
            part_notch = 0.015 * math.exp(-((t / 0.16) ** 2)) if vi == 3 else 0.0
            row.append((x, y, z_off + scallop + part_notch))
        top_rings.append(row)
    loft_rings(fbm, top_rings, cap_bottom=False, cap_top=False, closed_u=False)
    fbm.to_mesh(fringe.data)
    fbm.free()
    _apply_hair_uv(fringe)
    smooth_subsurf(fringe, levels=1, apply_mod=True)

    # Helper to build soft inward-hugging cheek & back hair ribbons
    def add_hair_ribbon(rname, parent_node, pts_ctrl, w_start, w_end, thick=0.009):
        robj = new_mesh_obj(rname, col, mat_hair, parent=parent_node)
        rbm = bmesh.new()
        n_seg = len(pts_ctrl)
        prev_ring = None
        for i, pt in enumerate(pts_ctrl):
            t = i / max(1, n_seg - 1)
            w = w_start * (1.0 - t) + w_end * t
            th = thick * (1.0 - 0.50 * t)
            p0 = Vector(pts_ctrl[max(0, i - 1)])
            p1 = Vector(pts_ctrl[min(n_seg - 1, i + 1)])
            tan = (p1 - p0)
            if tan.length < 1e-5:
                tan = Vector((0, 0, -1))
            tan.normalize()
            right = tan.cross(Vector((0, 1, 0)))
            if right.length < 1e-4:
                right = Vector((1, 0, 0))
            right.normalize()
            fwd = right.cross(tan).normalized()
            c = Vector(pt)
            ring_pts = [c - right * w + fwd * th, c + fwd * th * 1.2, c + right * w + fwd * th, c + right * (w * 0.72) - fwd * th, c - right * (w * 0.72) - fwd * th]
            ring_vs = [rbm.verts.new(rp) for rp in ring_pts]
            if prev_ring is not None:
                for k in range(5):
                    kn = (k + 1) % 5
                    rbm.faces.new((prev_ring[k], prev_ring[kn], ring_vs[kn], ring_vs[k]))
            else:
                rbm.faces.new(list(reversed(ring_vs)))
            prev_ring = ring_vs
        if prev_ring is not None:
            rbm.faces.new(prev_ring)
        bmesh.ops.recalc_face_normals(rbm, faces=rbm.faces)
        rbm.to_mesh(robj.data)
        rbm.free()
        _apply_hair_uv(robj)
        smooth_subsurf(robj, levels=1, apply_mod=True)
        return robj

    # Soft cheek-hugging temple locks curving naturally inward past chin
    for side in (-1.0, 1.0):
        drop_s = -0.015 if variant == "boy" else -0.068
        ctrl_s = [
            (side * 0.095, 0.048, 0.172),
            (side * 0.098, 0.056, 0.095),
            (side * 0.088, 0.062, 0.015),
            (side * 0.072, 0.054, drop_s),
        ]
        add_hair_ribbon(f"SideLock_{'L' if side < 0 else 'R'}", head, ctrl_s, 0.025, 0.008, thick=0.011)

    # 4. Lush Continuous Layered HairBack (sways dynamically in Godot!)
    hair_back = bpy.data.objects.new("HairBack", None)
    link_obj(hair_back, col)
    hair_back.parent = head
    hair_back.location = Vector((0.0, -0.040, 0.145))

    hb_obj = new_mesh_obj("HairBack_Mantle", col, mat_hair, parent=hair_back)
    hbbm = bmesh.new()
    drop = 0.135 if variant == "boy" else 0.20
    mantle_rings = []
    n_arc = 18
    for zi, z_val in enumerate((0.03, -drop * 0.33, -drop * 0.68, -drop)):
        row = []
        flare = 1.0 + 0.16 * (zi / 3.0)
        if variant == "languang":
            flare = (1., 1., .77, .48)[zi]
        for ai in range(n_arc):
            t = (ai / (n_arc - 1)) * 2.0 - 1.0  # -1..+1 around back hemisphere
            ang = math.pi + t * 1.15
            rx = 0.106 * flare
            ry = 0.075 * flare
            tip = .009*math.sin(ai*2.37) if zi == 3 else 0
            row.append((math.sin(ang) * rx, math.cos(ang) * ry - 0.010, z_val+tip))
        mantle_rings.append(row)
    loft_rings(hbbm, mantle_rings, cap_bottom=False, cap_top=False, closed_u=False)
    hbbm.to_mesh(hb_obj.data)
    hbbm.free()
    _apply_hair_uv(hb_obj)
    smooth_subsurf(hb_obj, levels=1, apply_mod=True)

    # v5.0.1: generic low twin-tails (black long straight hair, tied low at ear level)
    if variant == "jk":
        mat_tie = make_mat("Mat_HairTieNavy", (0.10, 0.14, 0.26, 1.0), roughness=0.55)
        for side in (-1.0, 1.0):
            ctrl_t = [
                (side * 0.084, -0.020, -0.012),
                (side * 0.112, -0.030, -0.064),
                (side * 0.122, -0.038, -0.140),
                (side * 0.116, -0.042, -0.320),
                (side * 0.104, -0.040, -0.470),
            ]
            add_hair_ribbon(f"TwinTail_{'L' if side < 0 else 'R'}", hair_back, ctrl_t, 0.034, 0.010, thick=0.016)
            tie = new_mesh_obj(f"HairTie_{'L' if side < 0 else 'R'}", col, mat_tie, parent=hair_back, loc=ctrl_t[0])
            tbm = bmesh.new()
            bmesh.ops.create_uvsphere(tbm, u_segments=14, v_segments=10, radius=0.020)
            for v in tbm.verts:
                v.co.x *= 1.25
                v.co.z *= 0.72
            tbm.to_mesh(tie.data)
            tbm.free()
            smooth_subsurf(tie, levels=1, apply_mod=True)

    # A loose tie at the nape, with tapered strands on the existing hair bone.
    if variant == "languang":
        for i in range(7):
            t = (i-3)/3
            add_hair_ribbon(f"Nape_{i}", hair_back, [
                (t*.049, -.060, .015), (t*.021, -.086, -.041),
                (t*.027, -.102, -.103), (t*.036+.009, -.108, -.192),
                (t*.031+.017, -.096, -.294+.037*math.sin(i*2.3))],
                .018, .002, .011)

    # Wire-frame glasses
    if variant == "languang":
        mat_clip = make_mat("Mat_HairClip", (0.86, 0.88, 0.92, 1.0), roughness=0.20, metallic=0.88)
        clip = new_mesh_obj("HairClip", col, mat_clip, parent=head, loc=(-0.068, 0.082, 0.178), rot=(0.15, 0.35, 0.3))
        cbm = bmesh.new()
        bmesh.ops.create_cube(cbm, size=1.0, matrix=Matrix.Diagonal((0.032, 0.008, 0.007, 1.0)))
        cbm.to_mesh(clip.data)
        cbm.free()

        mat_wire = make_mat("Mat_GlassesWire", (0.14, 0.15, 0.18, 1.0), roughness=0.18, metallic=0.92)
        mat_lens = make_mat("Mat_GlassesLens", (0.90, 0.96, 1.0, 1.0), roughness=0.04, metallic=0.0, alpha=0.14)
        gl = bpy.data.objects.new("Glasses", None)
        link_obj(gl, col)
        gl.parent = head
        gl.location = Vector((0.0, 0.116, 0.112))
        gbm = bmesh.new()
        for side in (-1.0, 1.0):
            cx = side * 0.032
            segs = 24
            r_in, r_out = 0.0205, 0.0225
            ring_f = [gbm.verts.new((cx + r_out * math.cos(2 * math.pi * s / segs), 0.002, r_out * 0.85 * math.sin(2 * math.pi * s / segs))) for s in range(segs)]
            ring_b = [gbm.verts.new((cx + r_out * math.cos(2 * math.pi * s / segs), -0.002, r_out * 0.85 * math.sin(2 * math.pi * s / segs))) for s in range(segs)]
            r_in_f = [gbm.verts.new((cx + r_in * math.cos(2 * math.pi * s / segs), 0.002, r_in * 0.85 * math.sin(2 * math.pi * s / segs))) for s in range(segs)]
            r_in_b = [gbm.verts.new((cx + r_in * math.cos(2 * math.pi * s / segs), -0.002, r_in * 0.85 * math.sin(2 * math.pi * s / segs))) for s in range(segs)]
            for s in range(segs):
                sn = (s + 1) % segs
                gbm.faces.new((ring_f[s], ring_f[sn], r_in_f[sn], r_in_f[s]))
                gbm.faces.new((ring_b[sn], ring_b[s], r_in_b[s], r_in_b[sn]))
                gbm.faces.new((ring_f[sn], ring_f[s], ring_b[s], ring_b[sn]))
        bmesh.ops.create_cube(gbm, size=1.0, matrix=Matrix.Translation((0.0, 0.0, 0.004)) @ Matrix.Diagonal((0.022, 0.003, 0.0025, 1.0)))
        for side in (-1.0, 1.0):
            bmesh.ops.create_cube(gbm, size=1.0, matrix=Matrix.Translation((side * 0.056, -0.054, 0.003)) @ Matrix.Diagonal((0.0025, 0.110, 0.0025, 1.0)))
        wire_obj = new_mesh_obj("Glasses_Frame", col, mat_wire, parent=gl)
        gbm.to_mesh(wire_obj.data)
        gbm.free()

        lbm = bmesh.new()
        for side in (-1.0, 1.0):
            bmesh.ops.create_circle(lbm, cap_ends=True, radius=0.0205, segments=24, matrix=Matrix.Translation((side * 0.032, 0.0, 0.0)) @ Euler((math.pi * 0.5, 0, 0)).to_matrix().to_4x4() @ Matrix.Diagonal((1.0, 0.85, 1.0, 1.0)))
        lens_obj = new_mesh_obj("Glasses_Lens", col, mat_lens, parent=gl)
        lbm.to_mesh(lens_obj.data)
        lbm.free()

    elif variant == "jk":
        mat_bow = make_mat("Mat_BackRibbon", (0.74, 0.14, 0.19, 1.0), roughness=0.55)
        bow = new_mesh_obj("HairBack_Bow", col, mat_bow, parent=hair_back, loc=(0.0, -0.095, -0.08))
        bbm = bmesh.new()
        bmesh.ops.create_cube(bbm, size=1.0, matrix=Matrix.Diagonal((0.022, 0.012, 0.020, 1.0)))
        for sx in (-1.0, 1.0):
            bmesh.ops.create_cube(bbm, size=1.0, matrix=Matrix.Translation((sx * 0.028, 0.0, 0.0)) @ Matrix.Diagonal((0.040, 0.010, 0.022, 1.0)))
        bbm.to_mesh(bow.data)
        bbm.free()
        smooth_subsurf(bow, levels=1, apply_mod=True)

    return head


def build_arm_and_hand(col, name, parent_torso, side, shoulder_loc, mat_sleeve, mat_skin, mat_cuff=None, cuff_h=0.0):
    # Subtle relaxed 7.5-degree outward A-pose so arms drape naturally beside torso with zero gap!
    arm = bpy.data.objects.new(name, None)
    link_obj(arm, col)
    arm.parent = parent_torso
    arm.location = Vector(shoulder_loc)
    arm.rotation_euler = Euler((0.0, side * 0.09, 0.0))

    sl_obj = new_mesh_obj(name + "_Sleeve", col, mat_sleeve, parent=arm)
    bm = bmesh.new()
    rings = [
        ell_ring(0.045, 0.060, 0.058, cx=side * 0.016, cy=0.0, segs=22),  # Tucks cleanly inside shoulder!
        ell_ring(0.000, 0.062, 0.058, cx=0.0, cy=0.0, segs=22),
        ell_ring(-0.17, 0.052, 0.050, cy=0.004, segs=22),
        ell_ring(-0.215, 0.056, 0.055, cy=-0.004, segs=22),
        ell_ring(-0.236, 0.047, 0.046, cy=0.003, segs=22),
        ell_ring(-0.256, 0.052, 0.048, cy=0.006, segs=22),
        ell_ring(-0.40, 0.043, 0.042, cx=0.0, cy=0.010, segs=22),
        ell_ring(-0.43, 0.037, 0.036, cx=0.0, cy=0.012, segs=22),
    ]
    loft_rings(bm, rings, cap_bottom=True, cap_top=True)
    bm.to_mesh(sl_obj.data)
    bm.free()
    smooth_subsurf(sl_obj, levels=2, apply_mod=True)

    if mat_cuff is not None and cuff_h > 0.0:
        cuff = new_mesh_obj(name + "_Cuff", col, mat_cuff, parent=arm)
        cbm = bmesh.new()
        loft_rings(cbm, [
            ell_ring(-0.43 + cuff_h, 0.038, 0.038, cx=0.0, cy=0.010, segs=22),
            ell_ring(-0.43,          0.035, 0.035, cx=0.0, cy=0.012, segs=22),
        ])
        cbm.to_mesh(cuff.data)
        cbm.free()
        smooth_subsurf(cuff, levels=1, apply_mod=True)

    # Continuous bridged wrist inside cuff -> delicate sculpted hand!
    wrist = new_mesh_obj(name + "_Wrist", col, mat_skin, parent=arm)
    wbm = bmesh.new()
    loft_rings(wbm, [
        ell_ring(-0.39, 0.023, 0.023, cx=0.0, cy=0.012, segs=16),
        ell_ring(-0.445, 0.020, 0.018, cx=0.0, cy=0.013, segs=16),
    ])
    wbm.to_mesh(wrist.data)
    wbm.free()
    smooth_subsurf(wrist, levels=1, apply_mod=True)

    hand = new_mesh_obj(name + "_Hand", col, mat_skin, parent=arm, loc=(0.0, 0.014, -0.458))
    hbm = bmesh.new()
    bmesh.ops.create_uvsphere(hbm, u_segments=14, v_segments=10, radius=0.022)
    for v in hbm.verts:
        v.co.x *= 0.62
        v.co.y *= 1.00
        v.co.z *= 1.25
    bmesh.ops.create_cone(hbm, cap_ends=True, segments=10, radius1=0.007, radius2=0.0055, depth=0.028,
                          matrix=Matrix.Translation((side * 0.013, 0.014, -0.006)) @ Euler((-0.3, side * 0.3, 0)).to_matrix().to_4x4())
    for fi, fy in enumerate((-0.011, -0.004, 0.004, 0.011)):
        flen = 0.032 - abs(fi - 1.5) * 0.004
        bmesh.ops.create_cone(hbm, cap_ends=True, segments=8, radius1=0.005, radius2=0.004, depth=flen,
                              matrix=Matrix.Translation((0.0, fy, -0.024 - flen * 0.35)))
    hbm.to_mesh(hand.data)
    hbm.free()
    smooth_subsurf(hand, levels=1, apply_mod=True)
    return arm


def build_sneaker(bm_shoe, bm_sole, cx=0.0, z_sole=0.0):
    rings_sole = [
        ell_ring(z_sole,        0.044, 0.114, cx=cx, cy=0.038, segs=24, front_pinch=0.06),
        ell_ring(z_sole + 0.028, 0.046, 0.116, cx=cx, cy=0.038, segs=24, front_pinch=0.06),
    ]
    loft_rings(bm_sole, rings_sole, cap_bottom=True, cap_top=True)
    rings_up = [
        ell_ring(z_sole + 0.026, 0.043, 0.109, cx=cx, cy=0.036, segs=24, front_pinch=0.05),
        ell_ring(z_sole + 0.062, 0.040, 0.088, cx=cx, cy=0.022, segs=24),
        ell_ring(z_sole + 0.092, 0.036, 0.052, cx=cx, cy=-0.002, segs=24),
    ]
    loft_rings(bm_shoe, rings_up, cap_bottom=True, cap_top=True)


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
            if name.startswith("Arm"):
                w = ramp(h, elbow, .115)
                weights = {name: 1-w, "Forearm"+name[-1]: w}
            elif name.startswith("Leg"):
                w = ramp(h, knee, .145)
                foot = ramp(h, .117, .06)
                weights = {name: 1-w, "Shin"+name[-1]: w-foot, "Foot"+name[-1]: foot}
            elif obj.name == "Skirt":
                w = .83 * ramp(h, hip-.13, .24)
                left = max(0., min(1., .5 + x * 4))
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


def build_languang_uniform_person(is_boy: bool = False, is_tommy: bool = False) -> None:
    clear_scene()
    if is_tommy:
        is_boy = True
    tag = "Hero_Tommy" if is_tommy else ("Hero_Boy" if is_boy else "Hero_Languang")
    col = ensure_collection(tag)

    face_img = load_img("face_boy.png" if is_boy else "face_girl.png")
    if not is_tommy:
        face_img = load_img("student_boy.png" if is_boy else "student_girl.png")
    hair_img = load_img("hair_strand.png")
    uni_img = load_img("tex_tommy_shirt.png" if is_tommy else ("uniform_boy_languang.png" if is_boy else "uniform_languang_winter.png"))
    pants_img = load_img("pants_denim.png" if is_tommy else "pants_languang.png")

    mat_face = make_mat("Mat_Face", roughness=0.48, sss=0.24, tex_img=face_img)
    mat_skin = make_mat("Mat_Skin", (0.47, 0.27, 0.175, 1.0) if is_boy else (0.58, 0.345, 0.23, 1.0), roughness=0.48, sss=0.25)
    mat_hair = make_mat("Mat_Hair", roughness=0.62, tex_img=hair_img, double_sided=True)
    mat_jacket = make_mat("Mat_TommyShirt" if is_tommy else "Mat_LanguangJacket", roughness=0.68 if is_tommy else 0.74, tex_img=uni_img)
    mat_navy_sl = make_mat("Mat_TommySleeve" if is_tommy else "Mat_LanguangSleeveNavy", (0.11, 0.64, 0.75, 1.0) if is_tommy else (0.021, 0.034, 0.069, 1.0), roughness=0.86)
    mat_white_sl = make_mat("Mat_LanguangSleeveWhite", (0.49, 0.52, 0.55, 1.0), roughness=0.86)
    mat_gold_sl = make_mat("Mat_LanguangGold", (0.93, 0.75, 0.20, 1.0), roughness=0.60)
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
        ell_ring(0.57,  0.073, 0.073, cy=-0.002, segs=36),
    ]
    loft_rings(bm, rings, cap_bottom=True, cap_top=True)
    bm.to_mesh(j_obj.data)
    bm.free()
    _apply_cylindrical_uv(j_obj, -0.07, 0.57)
    smooth_subsurf(j_obj, levels=2, apply_mod=True)

    if not is_tommy:
        ztab = new_mesh_obj("Torso_ZipPull", col, mat_zip, parent=torso, loc=(0.0, 0.112, 0.45))
        zbm = bmesh.new()
        bmesh.ops.create_cube(zbm, size=1.0, matrix=Matrix.Diagonal((0.012, 0.010, 0.026, 1.0)))
        zbm.to_mesh(ztab.data)
        zbm.free()

    neck = new_mesh_obj("Torso_Neck", col, mat_skin, parent=torso)
    nbm = bmesh.new()
    loft_rings(nbm, [ell_ring(0.50, 0.047, 0.047, cy=-0.002, segs=24), ell_ring(0.61, 0.041, 0.041, cy=0.0, segs=24)])
    nbm.to_mesh(neck.data)
    nbm.free()
    smooth_subsurf(neck, levels=1, apply_mod=True)

    build_sculpted_head(col, torso, (0.0, 0.0, 0.56), mat_face, mat_skin, mat_hair, variant="boy" if is_boy else "languang")

    # Sleeves overlapped seamlessly inside shoulders!
    for side in (-1.0, 1.0):
        arm = build_arm_and_hand(col, f"Arm{'L' if side < 0 else 'R'}", torso, side, (-side * (0.165 if is_boy else 0.155), 0.0, 0.445), mat_skin if is_tommy else mat_navy_sl, mat_skin)
        if is_tommy:
            acc = new_mesh_obj(f"Arm{'L' if side < 0 else 'R'}_ShortSleeve", col, mat_navy_sl, parent=arm)
            abm = bmesh.new()
            loft_rings(abm, [ell_ring(0.03, 0.056, 0.056, segs=22), ell_ring(-0.18, 0.050, 0.050, segs=22)], cap_bottom=True, cap_top=True)
            abm.to_mesh(acc.data)
            abm.free()
            smooth_subsurf(acc, levels=1, apply_mod=True)
        else:
            acc = new_mesh_obj(f"Arm{'L' if side < 0 else 'R'}_Yoke", col, mat_white_sl, parent=arm)
            abm = bmesh.new()
            loft_rings(abm, [ell_ring(-0.04, 0.052, 0.052, cx=0.0, cy=0.0, segs=22), ell_ring(-0.14, 0.047, 0.047, cx=0.0, cy=0.002, segs=22)])
            abm.to_mesh(acc.data)
            abm.free()
            smooth_subsurf(acc, levels=1, apply_mod=True)

            ycap = new_mesh_obj(f"Arm{'L' if side < 0 else 'R'}_Gold", col, mat_gold_sl, parent=arm)
            ybm = bmesh.new()
            loft_rings(ybm, [ell_ring(0.025, 0.049, 0.049, cx=side * 0.01, cy=0.0, segs=22), ell_ring(-0.042, 0.054, 0.054, cx=0.0, cy=0.0, segs=22)])
            ybm.to_mesh(ycap.data)
            ybm.free()
            smooth_subsurf(ycap, levels=1, apply_mod=True)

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
        _apply_cylindrical_uv(pant, -hip_h + 0.07, 0.06)
        smooth_subsurf(pant, levels=2, apply_mod=True)

        shoe = new_mesh_obj(lname + "_Shoe", col, mat_shoe, parent=leg)
        sole = new_mesh_obj(lname + "_Sole", col, mat_sole, parent=leg)
        bm_sh, bm_so = bmesh.new(), bmesh.new()
        build_sneaker(bm_sh, bm_so, cx=0.0, z_sole=-hip_h)
        bm_sh.to_mesh(shoe.data)
        bm_so.to_mesh(sole.data)
        bm_sh.free()
        bm_so.free()
        smooth_subsurf(shoe, levels=2, apply_mod=True)
        smooth_subsurf(sole, levels=1, apply_mod=True)

    if not is_tommy:
        bind_student(col, hip_h)
    out_glb = OUT_DIR / ("hero_vice_tommy.glb" if is_tommy else ("hero_boy_uniform.glb" if is_boy else "hero_languang_girl.glb"))
    bpy.ops.export_scene.gltf(filepath=str(out_glb), export_format="GLB", export_yup=True)
    print(f"Exported {out_glb}")


def build_hero_jk_girl() -> None:
    clear_scene()
    col = ensure_collection("Hero_JK")

    face_img = load_img("student_girl.png")
    hair_img = load_img("hair_strand.png")
    jk_img = load_img("uniform_jk_sailor.png")
    cat_img = load_img("plush_cat.png")

    mat_face = make_mat("Mat_Face", roughness=0.48, sss=0.24, tex_img=face_img)
    mat_skin = make_mat("Mat_Skin", (0.58, 0.345, 0.23, 1.0), roughness=0.48, sss=0.25)
    mat_hair = make_mat("Mat_Hair", roughness=0.62, tex_img=hair_img, double_sided=True)
    mat_jk_top = make_mat("Mat_JKSailorTop", roughness=0.72, tex_img=jk_img)
    mat_navy = make_mat("Mat_JKSkirtNavy", (0.09, 0.12, 0.20, 1.0), roughness=0.74, double_sided=True)
    mat_cream = make_mat("Mat_JKCream", (0.96, 0.94, 0.90, 1.0), roughness=0.66)
    mat_crimson = make_mat("Mat_JKCrimson", (0.76, 0.13, 0.19, 1.0), roughness=0.58)
    mat_sock = make_mat("Mat_SlouchSocks", (0.95, 0.94, 0.92, 1.0), roughness=0.82)
    mat_shoe = make_mat("Mat_JKSneaker", (0.95, 0.95, 0.96, 1.0), roughness=0.38)
    mat_sole = make_mat("Mat_JKSole", (0.85, 0.86, 0.88, 1.0), roughness=0.58)
    mat_bag = make_mat("Mat_CanvasBag", (0.14, 0.16, 0.22, 1.0), roughness=0.82)
    mat_brass = make_mat("Mat_BrassClasp", (0.86, 0.68, 0.24, 1.0), roughness=0.25, metallic=0.85)
    mat_cat = make_mat("Mat_CatPlush", roughness=0.86, tex_img=cat_img)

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
        ell_ring(0.46, 0.068, 0.060, cy=0.0, segs=36),
    ]
    loft_rings(bm, rings, cap_bottom=True, cap_top=True)
    bm.to_mesh(t_obj.data)
    bm.free()
    _apply_cylindrical_uv(t_obj, -0.02, 0.47)
    smooth_subsurf(t_obj, levels=2, apply_mod=True)

    neck = new_mesh_obj("Torso_Neck", col, mat_skin, parent=torso)
    nbm = bmesh.new()
    loft_rings(nbm, [ell_ring(0.43, 0.043, 0.043, cy=0.0, segs=24), ell_ring(0.60, 0.038, 0.038, cy=0.0, segs=24)])
    nbm.to_mesh(neck.data)
    nbm.free()
    smooth_subsurf(neck, levels=1, apply_mod=True)

    # Prominent crisp crimson JK ribbon bow sitting proudly in front of collar V!
    bow = new_mesh_obj("Torso_Ribbon", col, mat_crimson, parent=torso, loc=(0.0, 0.128, 0.355))
    rbm = bmesh.new()
    bmesh.ops.create_cube(rbm, size=1.0, matrix=Matrix.Diagonal((0.026, 0.018, 0.024, 1.0)))
    for side in (-1.0, 1.0):
        bmesh.ops.create_cube(rbm, size=1.0, matrix=Matrix.Translation((side * 0.036, -0.003, 0.004)) @ Euler((0, -side * 0.18, 0)).to_matrix().to_4x4() @ Matrix.Diagonal((0.056, 0.014, 0.034, 1.0)))
        bmesh.ops.create_cube(rbm, size=1.0, matrix=Matrix.Translation((side * 0.020, 0.002, -0.058)) @ Euler((0, side * 0.14, 0)).to_matrix().to_4x4() @ Matrix.Diagonal((0.022, 0.008, 0.108, 1.0)))
    rbm.to_mesh(bow.data)
    rbm.free()
    bevel_auto(bow, width=0.003, segments=2)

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
        for ci, dz in enumerate((-0.398, -0.418)):
            st = new_mesh_obj(f"Arm{'L' if side < 0 else 'R'}_Stripe_{ci}", col, mat_crimson, parent=arm)
            sbm = bmesh.new()
            loft_rings(sbm, [ell_ring(dz + 0.006, 0.039, 0.039, cx=0.0, cy=0.011, segs=22), ell_ring(dz - 0.006, 0.039, 0.039, cx=0.0, cy=0.011, segs=22)], cap_bottom=False, cap_top=False)
            sbm.to_mesh(st.data)
            sbm.free()

    bag = new_mesh_obj("Torso_Bag", col, mat_bag, parent=torso, loc=(0.155, -0.025, -0.04), rot=(0.06, 0.08, -0.18))
    bbm = bmesh.new()
    bmesh.ops.create_cube(bbm, size=1.0, matrix=Matrix.Diagonal((0.085, 0.22, 0.17, 1.0)))
    bbm.to_mesh(bag.data)
    bbm.free()
    bevel_auto(bag, width=0.012, segments=2)

    clasp = new_mesh_obj("Torso_BagClasp", col, mat_brass, parent=bag, loc=(0.045, 0.0, -0.01))
    clbm = bmesh.new()
    bmesh.ops.create_cube(clbm, size=1.0, matrix=Matrix.Diagonal((0.012, 0.032, 0.022, 1.0)))
    clbm.to_mesh(clasp.data)
    clbm.free()

    cat = new_mesh_obj("Torso_CatPlushie", col, mat_cat, parent=torso, loc=(0.195, 0.055, -0.05))
    cbm = bmesh.new()
    bmesh.ops.create_uvsphere(cbm, u_segments=22, v_segments=16, radius=0.042)
    for es in (-1.0, 1.0):
        bmesh.ops.create_cone(cbm, cap_ends=True, segments=12, radius1=0.015, radius2=0.003, depth=0.026,
                              matrix=Matrix.Translation((es * 0.024, 0.0, 0.040)) @ Euler((0, es * 0.22, 0)).to_matrix().to_4x4())
    cbm.to_mesh(cat.data)
    cbm.free()
    cm = cat.data
    cm.uv_layers.new(name="UVMap")
    cuv = cm.uv_layers.active.data
    cverts = cm.vertices
    for poly in cm.polygons:
        for li in poly.loop_indices:
            co = cverts[cm.loops[li].vertex_index].co
            cuv[li].uv = (max(0.04, min(0.96, 0.50 - co.x / 0.09)), max(0.04, min(0.96, 0.50 + co.z / 0.11)))
    smooth_subsurf(cat, levels=2, apply_mod=True)

    # 36 crisp knife-pleated skirt folds
    skirt = new_mesh_obj("Skirt", col, mat_navy, parent=root, loc=(0.0, 0.0, 0.86))
    skbm = bmesh.new()
    segs = 72
    sk_rings = []
    for z, r_base, pleat in ((0.06, 0.136, 0.002), (-0.07, 0.176, 0.012), (-0.20, 0.228, 0.019), (-0.29, 0.252, 0.023)):
        ring = []
        for s in range(segs):
            a = 2.0 * math.pi * s / segs
            r = r_base + (pleat if s % 2 == 0 else -pleat * 0.65)
            ring.append((r * math.cos(a), r * 0.80 * math.sin(a), z))
        sk_rings.append(ring)
    loft_rings(skbm, sk_rings, cap_bottom=False, cap_top=True)
    skbm.to_mesh(skirt.data)
    skbm.free()
    for p in skirt.data.polygons:
        p.use_smooth = True

    for side in (-1.0, 1.0):
        lname = f"Leg{'L' if side < 0 else 'R'}"
        leg = bpy.data.objects.new(lname, None)
        link_obj(leg, col)
        leg.parent = root
        leg.location = Vector((-side * 0.078, 0.0, 0.86))

        skin_leg = new_mesh_obj(lname + "_Skin", col, mat_skin, parent=leg)
        lbm = bmesh.new()
        loft_rings(lbm, [
            ell_ring(0.02,  0.072, 0.070, segs=24),
            ell_ring(-0.08, 0.068, 0.066, segs=24),
            ell_ring(-0.36, 0.056, 0.054, cy=0.004, segs=24),
            ell_ring(-0.56, 0.044, 0.044, cy=-0.002, segs=24),
            ell_ring(-0.62, 0.041, 0.041, cy=0.0, segs=24),
        ])
        lbm.to_mesh(skin_leg.data)
        lbm.free()
        smooth_subsurf(skin_leg, levels=2, apply_mod=True)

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
        smooth_subsurf(shoe, levels=2, apply_mod=True)
        smooth_subsurf(sole, levels=1, apply_mod=True)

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
    build_hero_jk_girl()
    build_languang_uniform_person(is_boy=True, is_tommy=False)
    build_languang_uniform_person(is_boy=True, is_tommy=True)
    build_campus_vehicles()
    if os.getenv("CAMPUS_TEST_BUILD") != "1" and os.getenv("CAMPUS_GAMEPLAY_MEDIA") != "1":
        render_showcases()


if __name__ == "__main__":
    main()
