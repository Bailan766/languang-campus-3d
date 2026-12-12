"""Languang Campus HQ Builder & Cycles Verification Renderer (Blender 4.2 LTS Headless).

Uses ONLY Blender's bundled Python modules (bpy, bmesh, mathutils, numpy, stdlib).
Expects `gen_signs.py` to have prepared documentary-tinted PBR PNGs & CJK signage PNGs in `<tex_work>`.

Outputs to `<out_dir>`:
  - campus_hq.glb          (campus-only subject, zero X off-campus fake blocks, glTF-compliant PBR + real-photo signs)
  - campus_tree_hq.glb     (normalized scanned 3D tree ready for Godot MultiMeshInstance3D)
  - cycles_v1_aligned.jpg  (exact V1 7.5s drone camera Cycles path-traced verification render)
  - cycles_v2_aligned.jpg  (exact V2 33.1s drone camera Cycles path-traced verification render)
  - cycles_v3_aligned.jpg  (exact V3 31.4s drone camera Cycles path-traced verification render)
  - cycles_ground_plaza.jpg (human eye-level Cycles path-traced verification render)
  - languang_campus_hq_v3.blend
"""
import base64
import json
import math
import sys
from pathlib import Path

import bpy
import bmesh
import numpy as np
from mathutils import Matrix, Vector

argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
if len(argv) < 4:
    raise SystemExit('Usage: blender -b -P build_campus_hq.py -- <payload_dir> <repo_root> <tex_work> <out_dir>')

PAYLOAD = Path(argv[0]).resolve()
REPO = Path(argv[1]).resolve()
TEX_WORK = Path(argv[2]).resolve()
OUT = Path(argv[3]).resolve()
OUT.mkdir(parents=True, exist_ok=True)

DATA_R2 = REPO / 'lab' / 'R2'
LAYOUT = json.loads((DATA_R2 / 'layout.json').read_text(encoding='utf8'))
REG = json.loads((DATA_R2 / 'registration.json').read_text(encoding='utf8'))
CAMERAS = json.loads((DATA_R2 / 'cameras.json').read_text(encoding='utf8'))

ORIGIN_PX = REG.get('pixel_origin', [781.5, 655.0])
M_PER_PX = REG['metres_per_rectified_pixel']
FAC = LAYOUT['uniformScale']


def px_to_blender(px, h_raw, pz):
    gx = (px - ORIGIN_PX[0]) * M_PER_PX
    gz = (pz - ORIGIN_PX[1]) * M_PER_PX
    gy = h_raw * FAC
    return Vector((gx, -gz, gy))


def load_img(path, non_color=False):
    img = bpy.data.images.load(str(path), check_existing=True)
    img.colorspace_settings.name = 'Non-Color' if non_color else 'sRGB'
    img.pack()
    return img


def apply_metric_box_uv(obj, tile_m=2.8):
    mesh = obj.data
    if not mesh.uv_layers:
        mesh.uv_layers.new(name='UVMap')
    uv_layer = mesh.uv_layers.active.data
    inv = 1.0 / tile_m
    verts = mesh.vertices
    for poly in mesh.polygons:
        n = poly.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for li in poly.loop_indices:
            v = verts[mesh.loops[li].vertex_index].co
            if az > 0.62:
                uv_layer[li].uv = (v.x * inv, v.y * inv)
            elif ax > ay:
                uv_layer[li].uv = (v.y * inv, v.z * inv)
            else:
                uv_layer[li].uv = (v.x * inv, v.z * inv)


def build_realistic_material(mat):
    """Direct 100% glTF-2.0-compliant Principled BSDF materials using pre-tinted documentary PBR textures."""
    name = mat.name.split('.')[0]
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new('ShaderNodeOutputMaterial')
    out.location = (520, 0)
    bsdf = nt.nodes.new('ShaderNodeBsdfPrincipled')
    bsdf.location = (200, 0)
    nt.links.new(bsdf.outputs['BSDF'], out.inputs['Surface'])

    # Map R2 material name -> (texture_pack, normal_strength, tile_m)
    pack_map = {
        'brick':   ('brick',   0.68, 2.6),
        'warm':    ('brick',   0.62, 2.6),
        'peach':   ('brick',   0.58, 2.8),
        'rust':    ('brick',   0.64, 2.6),
        'wine':    ('brick',   0.66, 2.6),
        'pink':    ('brick',   0.38, 3.2),
        'rose':    ('brick',   0.38, 3.2),
        'terrace': ('paving',  0.48, 2.2),
        'pave':    ('paving',  0.54, 1.9),
        'roof':    ('paving',  0.34, 4.0),
        'slab':    ('paving',  0.38, 3.2),
        'road':    ('asphalt', 0.48, 4.2),
        'soil':    ('asphalt', 0.44, 4.0),
        'lawn':    ('grass',   0.62, 4.0),
        'green':   ('grass',   0.65, 3.2),
        'fern':    ('grass',   0.68, 2.5),
        'pitch':   ('grass',   0.46, 5.5),
        'stripe':  ('grass',   0.46, 5.5),
    }

    if name in pack_map:
        pack, norm_str, tile_m = pack_map[name]
        albedo_p = TEX_WORK / 'tinted' / f'{name}.png'
        normal_p = TEX_WORK / 'tex' / f'{pack}_normal.png'
        rough_p = TEX_WORK / 'tex' / f'{pack}_roughness.png'

        if albedo_p.is_file():
            tc = nt.nodes.new('ShaderNodeTexImage')
            tc.image = load_img(albedo_p, non_color=False)
            tc.location = (-360, 220)
            nt.links.new(tc.outputs['Color'], bsdf.inputs['Base Color'])

        if rough_p.is_file():
            tr = nt.nodes.new('ShaderNodeTexImage')
            tr.image = load_img(rough_p, non_color=True)
            tr.location = (-360, -10)
            nt.links.new(tr.outputs['Color'], bsdf.inputs['Roughness'])
        else:
            bsdf.inputs['Roughness'].default_value = 0.86

        if normal_p.is_file():
            tn = nt.nodes.new('ShaderNodeTexImage')
            tn.image = load_img(normal_p, non_color=True)
            tn.location = (-360, -240)
            nm = nt.nodes.new('ShaderNodeNormalMap')
            nm.inputs['Strength'].default_value = norm_str
            nm.location = (-60, -240)
            nt.links.new(tn.outputs['Color'], nm.inputs['Color'])
            nt.links.new(nm.outputs['Normal'], bsdf.inputs['Normal'])

        bsdf.inputs['Metallic'].default_value = 0.0
        return tile_m

    if name in ('glass', 'blue', 'aqua'):
        col_map = {'glass': (0.07, 0.13, 0.19, 1.0), 'blue': (0.09, 0.19, 0.31, 1.0), 'aqua': (0.18, 0.36, 0.46, 1.0)}
        bsdf.inputs['Base Color'].default_value = col_map[name]
        bsdf.inputs['Roughness'].default_value = 0.06
        bsdf.inputs['Metallic'].default_value = 0.52
        return 3.0

    if name == 'dark':
        # Soft sunlit-bounce concrete gray for corridor depth (never pitch black!)
        bsdf.inputs['Base Color'].default_value = (0.20, 0.22, 0.24, 1.0)
        bsdf.inputs['Roughness'].default_value = 0.88
        return 3.0

    if name == 'gold':
        bsdf.inputs['Base Color'].default_value = (0.78, 0.60, 0.28, 1.0)
        bsdf.inputs['Metallic'].default_value = 0.88
        bsdf.inputs['Roughness'].default_value = 0.22
        return 2.0

    if name in ('rim', 'ash', 'jade', 'slate'):
        cols = {
            'rim': (0.82, 0.80, 0.76, 1.0),
            'ash': (0.50, 0.52, 0.52, 1.0),
            'jade': (0.16, 0.40, 0.38, 1.0),
            'slate': (0.34, 0.38, 0.40, 1.0),
        }
        bsdf.inputs['Base Color'].default_value = cols[name]
        bsdf.inputs['Metallic'].default_value = 0.28 if name in ('rim', 'ash') else 0.16
        bsdf.inputs['Roughness'].default_value = 0.48
        return 3.0

    if name in ('track', 'court', 'surf'):
        cols = {'track': (0.56, 0.24, 0.20, 1.0), 'court': (0.64, 0.38, 0.26, 1.0), 'surf': (0.28, 0.48, 0.52, 1.0)}
        bsdf.inputs['Base Color'].default_value = cols[name]
        bsdf.inputs['Roughness'].default_value = 0.86
        return 2.0

    bsdf.inputs['Base Color'].default_value = tuple(mat.diffuse_color)
    bsdf.inputs['Roughness'].default_value = 0.78
    return 2.5


def make_textured_plane(name, png_path, px, h_raw, pz, w_m, h_m, yaw_deg=0.0, collection=None, emissive=0.0):
    img = load_img(png_path, non_color=False)
    mat = bpy.data.materials.new(name=f'Mat_{name}')
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get('Principled BSDF')
    tex = nt.nodes.new('ShaderNodeTexImage')
    tex.image = img
    nt.links.new(tex.outputs['Color'], bsdf.inputs['Base Color'])
    nt.links.new(tex.outputs['Alpha'], bsdf.inputs['Alpha'])
    bsdf.inputs['Roughness'].default_value = 0.42
    if hasattr(mat, 'blend_method'):
        mat.blend_method = 'CLIP'
    mat.use_backface_culling = False
    if emissive > 0.0 and 'Emission Color' in bsdf.inputs:
        nt.links.new(tex.outputs['Color'], bsdf.inputs['Emission Color'])
        bsdf.inputs['Emission Strength'].default_value = emissive

    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    hw, hh = w_m / 2.0, h_m / 2.0
    v0 = bm.verts.new((-hw, 0, -hh))
    v1 = bm.verts.new((hw, 0, -hh))
    v2 = bm.verts.new((hw, 0, hh))
    v3 = bm.verts.new((-hw, 0, hh))
    face = bm.faces.new((v0, v1, v2, v3))
    uv = bm.loops.layers.uv.new('UVMap')
    for loop, uv_co in zip(face.loops, [(0, 0), (1, 0), (1, 1), (0, 1)]):
        loop[uv].uv = uv_co
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(mat)
    obj.location = px_to_blender(px, h_raw, pz)
    obj.rotation_euler = (0.0, 0.0, math.radians(yaw_deg))
    (collection or bpy.context.scene.collection).objects.link(obj)
    return obj


def add_real_campus_details(detail_col):
    signs = TEX_WORK / 'signs'
    make_textured_plane('Sign_MainMotto', signs / 'sign_main_motto.png', 781.5, 25.85, 663.3, 22.8, 2.3, 0.0, detail_col)
    make_textured_plane('Sign_MainWest', signs / 'sign_main_west.png', 689, 13.05, 655.7, 21.5, 2.55, 0.0, detail_col)
    make_textured_plane('Sign_MainEast', signs / 'sign_main_east.png', 874, 13.05, 655.7, 21.5, 2.55, 0.0, detail_col)
    make_textured_plane('Sign_MainLED', signs / 'sign_main_led.png', 781.5, 4.18, 665.2, 16.2, 1.10, 0.0, detail_col, emissive=1.3)
    make_textured_plane('Sign_WestWingRoof', signs / 'sign_west_roof.png', 457, 17.0, 788.2, 25.0, 3.2, 0.0, detail_col)
    make_textured_plane('Sign_EastWingRoof', signs / 'sign_east_roof.png', 1112, 17.0, 799.2, 25.0, 3.2, 0.0, detail_col)

    for cx in (952, 617.5):
        make_textured_plane(f'Sign_LG1_{cx}', signs / 'sign_lg1.png', cx, 8.2, 646.6, 10.4, 1.95, 0.0, detail_col)
        make_textured_plane(f'Sign_WM1_{cx}', signs / 'sign_wm1.png', cx, 4.35, 646.6, 10.4, 1.95, 0.0, detail_col)

    make_textured_plane('Mural_SZJ_W', signs / 'sign_sanzijing.png', 597.5, 5.6, 734, 7.6, 5.0, 90.0, detail_col)
    make_textured_plane('Mural_SZJ_E', signs / 'sign_sanzijing.png', 976.5, 5.6, 744, 7.6, 5.0, -90.0, detail_col)

    for l_px, r_px, f_px, bays, tag in [(1037, 1187, 800, 7, 'ES'), (977, 1075, 764, 5, 'EM'),
                                        (382, 532, 789, 7, 'WS'), (500, 597, 754, 5, 'WM')]:
        step = (r_px - l_px) / bays
        bw = step * M_PER_PX * 0.86
        for i in range(bays):
            cx = l_px + step * (i + 0.5)
            make_textured_plane(f'Board_{tag}_{i}', signs / f'board_{i % 4}.png', cx, 3.05, f_px + 0.48, bw, 1.26, 0.0, detail_col)

    make_textured_plane('Banner_Ave_1', signs / 'banner_avenue.png', 965, 5.35, 1106, 13.5, 1.35, 90.0, detail_col)
    make_textured_plane('Banner_Ave_2', signs / 'banner_avenue.png', 1245, 5.35, 1106, 13.5, 1.35, 90.0, detail_col)

    # 4 red lanterns under Main Building canopy
    lantern_mat = bpy.data.materials.new('Mat_RedLantern')
    lantern_mat.use_nodes = True
    lbsdf = lantern_mat.node_tree.nodes.get('Principled BSDF')
    lbsdf.inputs['Base Color'].default_value = (0.78, 0.10, 0.09, 1.0)
    lbsdf.inputs['Roughness'].default_value = 0.42
    if 'Emission Color' in lbsdf.inputs:
        lbsdf.inputs['Emission Color'].default_value = (0.95, 0.22, 0.12, 1.0)
        lbsdf.inputs['Emission Strength'].default_value = 0.35

    for idx, lx in enumerate([760, 774.5, 788.5, 803]):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=10, radius=0.62,
                                             location=px_to_blender(lx, 3.85, 666.0))
        obj = bpy.context.active_object
        obj.name = f'Lantern_{idx}'
        obj.scale = (1.18, 1.18, 0.80)
        obj.data.materials.append(lantern_mat)
        for c in list(obj.users_collection):
            c.objects.unlink(obj)
        detail_col.objects.link(obj)

    # Colorful bunting under skybridges & along Tree-lined Avenue
    bunting_colors = [
        (0.84, 0.24, 0.26, 1.0), (0.90, 0.58, 0.32, 1.0), (0.90, 0.78, 0.34, 1.0),
        (0.20, 0.60, 0.52, 1.0), (0.18, 0.54, 0.72, 1.0), (0.86, 0.42, 0.56, 1.0),
    ]
    bunting_mats = []
    for ci, col in enumerate(bunting_colors):
        m = bpy.data.materials.new(f'Mat_Bunting_{ci}')
        m.use_nodes = True
        m.use_backface_culling = False
        m.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value = col
        m.node_tree.nodes.get('Principled BSDF').inputs['Roughness'].default_value = 0.72
        bunting_mats.append(m)

    mesh = bpy.data.meshes.new('Campus_Bunting')
    bm = bmesh.new()

    def add_span(x0, x1, z0, z1, y_raw, rows, count, along_z=False):
        for r in range(rows):
            frac = (r + 0.5) / rows
            a = px_to_blender(x0 + (x1 - x0) * frac if along_z else x0, y_raw, z0 if along_z else z0 + (z1 - z0) * frac)
            b = px_to_blender(x0 + (x1 - x0) * frac if along_z else x1, y_raw, z1 if along_z else z0 + (z1 - z0) * frac)
            d = b - a
            if d.length < 1e-3:
                continue
            u = d.normalized()
            for i in range(count):
                t = (i + 0.5) / count
                p = a.lerp(b, t)
                p.z -= math.sin(t * math.pi) * 0.32
                v0 = bm.verts.new(p - u * 0.22)
                v1 = bm.verts.new(p + u * 0.22)
                v2 = bm.verts.new(p + Vector((0, 0, -0.56)))
                f = bm.faces.new((v0, v1, v2))
                f.material_index = (r * 3 + i) % len(bunting_mats)

    add_span(597, 638, 634, 646, 3.55, 5, 16, False)
    add_span(925, 979, 634, 646, 3.55, 5, 16, False)
    add_span(604, 634, 660, 718, 4.7, 5, 10, False)
    add_span(930, 962, 660, 718, 4.7, 5, 10, False)
    for xpx in range(840, 1420, 32):
        add_span(xpx, xpx, 1076, 1136, 5.2, 1, 14, True)

    bm.to_mesh(mesh)
    bm.free()
    b_obj = bpy.data.objects.new('Campus_Bunting', mesh)
    for m in bunting_mats:
        b_obj.data.materials.append(m)
    detail_col.objects.link(b_obj)

    # Batch AC outdoor units on Main Building & Wing facades
    ac_mat = bpy.data.materials.new('Mat_ACUnit')
    ac_mat.use_nodes = True
    ac_mat.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value = (0.84, 0.85, 0.84, 1.0)
    ac_mat.node_tree.nodes.get('Principled BSDF').inputs['Roughness'].default_value = 0.58

    ac_mesh = bpy.data.meshes.new('Campus_ACUnits')
    bm = bmesh.new()
    for l_px, r_px, west in [(638, 736, True), (827, 925, False)]:
        x0 = l_px + (10 if west else 2)
        x1 = r_px - (2 if west else 10)
        for fl in range(1, 6):
            y_r = (fl + 0.16) * (22.2 / 6.0)
            for j in range(0, 8, 2):
                x = x0 + ((x1 - x0) / 8.0) * (j + 0.5)
                center = px_to_blender(x, y_r, 655.7)
                bmesh.ops.create_cube(bm, size=1.0,
                                      matrix=Matrix.Translation(center) @ Matrix.Diagonal((0.82, 0.34, 0.56, 1.0)))
    bm.to_mesh(ac_mesh)
    bm.free()
    ac_obj = bpy.data.objects.new('Campus_ACUnits', ac_mesh)
    ac_obj.data.materials.append(ac_mat)
    detail_col.objects.link(ac_obj)


def export_glb_safe(out_path):
    try:
        bpy.ops.export_scene.gltf(
            filepath=str(out_path),
            export_format='GLB',
            export_texcoords=True,
            export_normals=True,
            export_materials='EXPORT',
            export_lights=False,
            export_cameras=False,
            export_image_format='WEBP',
            export_image_quality=82,
        )
    except TypeError:
        bpy.ops.export_scene.gltf(
            filepath=str(out_path),
            export_format='GLB',
            export_texcoords=True,
            export_normals=True,
            export_materials='EXPORT',
            export_lights=False,
            export_cameras=False,
        )


def build_tree_template_meshes():
    """Build normalized, decimated 3D scanned tree template meshes (bark, leaves, branches)."""
    tree_json_path = TEX_WORK / 'tree_lod.json'
    if not tree_json_path.is_file():
        return []
    tree_lod_json = json.loads(tree_json_path.read_text(encoding='utf8'))

    mat_defs = [
        ('Tree_Bark', TEX_WORK / 'tex' / 'tree_trunk.png', False),
        ('Tree_Leaves', TEX_WORK / 'tex' / 'tree_leaves.png', True),
        ('Tree_Branches', TEX_WORK / 'tex' / 'tree_branches.png', False),
    ]
    mats = []
    for name, path, double_sided in mat_defs:
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        m.use_backface_culling = not double_sided
        nt = m.node_tree
        bsdf = nt.nodes.get('Principled BSDF')
        bsdf.inputs['Roughness'].default_value = 0.86
        if path.is_file():
            t = nt.nodes.new('ShaderNodeTexImage')
            t.image = load_img(path, non_color=False)
            nt.links.new(t.outputs['Color'], bsdf.inputs['Base Color'])
        mats.append(m)

    lod = tree_lod_json['lods'][0]
    b = tree_lod_json['bounds']
    sx = 1.0 / max(0.01, b['width'])
    sy = 1.0 / max(0.01, b['height'])
    sz = 1.0 / max(0.01, b['depth'])

    part_meshes = []
    for idx, part in enumerate(lod['meshes']):
        pos = np.frombuffer(base64.b64decode(part['position']), dtype='<f4').reshape(-1, 3)
        uvs = np.frombuffer(base64.b64decode(part['uv']), dtype='<f4').reshape(-1, 2)
        indices = np.frombuffer(base64.b64decode(part['indices']), dtype='<u4').reshape(-1, 3)

        # Convert Y-up glTF coords -> Z-up Blender coords normalized to unit bounds
        pts = np.stack([pos[:, 0] * sx, -pos[:, 2] * sz, pos[:, 1] * sy], axis=1)

        if part['material'] == 1:
            # Disconnected leaf cards: NEVER run Collapse Decimate (it shreds leaves into bare twigs)!
            # Keep 34% of intact leaf triangles (~5,100 lush cards) and scale each card 1.65x around its centroid.
            keep = indices[::3]
            tri_pts = pts[keep]                           # (N, 3, 3)
            tri_uvs = uvs[keep]                           # (N, 3, 2)
            centroids = tri_pts.mean(axis=1, keepdims=True)
            tri_pts = centroids + (tri_pts - centroids) * 1.68
            n_tri = len(keep)
            flat_pts = tri_pts.reshape(-1, 3)
            flat_uvs = tri_uvs.reshape(-1, 2)
            verts = [tuple(map(float, p)) for p in flat_pts]
            faces = [(i * 3, i * 3 + 1, i * 3 + 2) for i in range(n_tri)]
            mesh = bpy.data.meshes.new(f'TreePart_{idx}_Lush')
            mesh.from_pydata(verts, [], faces)
            mesh.uv_layers.new(name='UVMap')
            uv_data = mesh.uv_layers.active.data
            for poly in mesh.polygons:
                for li in poly.loop_indices:
                    vi = mesh.loops[li].vertex_index
                    uv_data[li].uv = (float(flat_uvs[vi][0]), float(1.0 - flat_uvs[vi][1]))
            mesh.update()
            mesh.materials.append(mats[part['material']])
        else:
            verts = [tuple(map(float, p)) for p in pts]
            faces = [(int(f[0]), int(f[1]), int(f[2])) for f in indices]
            mesh = bpy.data.meshes.new(f'TreePart_{idx}')
            mesh.from_pydata(verts, [], faces)
            mesh.uv_layers.new(name='UVMap')
            uv_data = mesh.uv_layers.active.data
            for poly in mesh.polygons:
                for li in poly.loop_indices:
                    vi = mesh.loops[li].vertex_index
                    uv_data[li].uv = (float(uvs[vi][0]), float(1.0 - uvs[vi][1]))
            mesh.update()
            mesh.materials.append(mats[part['material']])
            if part['material'] == 2:
                # Light decimate on continuous branch geometry only
                tmp = bpy.data.objects.new(f'_TmpDecimate_{idx}', mesh)
                bpy.context.scene.collection.objects.link(tmp)
                mod = tmp.modifiers.new('Decimate', 'DECIMATE')
                mod.ratio = 0.55
                deps = bpy.context.evaluated_depsgraph_get()
                eval_obj = tmp.evaluated_get(deps)
                new_mesh = bpy.data.meshes.new_from_object(eval_obj)
                new_mesh.name = f'TreePart_{idx}_Opt'
                bpy.data.objects.remove(tmp, do_unlink=True)
                bpy.data.meshes.remove(mesh, do_unlink=True)
                mesh = new_mesh

        part_meshes.append(mesh)
    return part_meshes


def populate_campus_trees_in_cycles(scene, tree_meshes):
    """Instance all 698 scanned trees + whitewash/red-ring trunks into the Cycles scene for authentic verification renders."""
    trees_path = REPO / 'walk-src' / 'r2-trees-data.json'
    if not trees_path.is_file() or not tree_meshes:
        return
    trees_data = json.loads(trees_path.read_text(encoding='utf8'))
    tree_col = bpy.data.collections.new('Campus_Trees_698')
    scene.collection.children.link(tree_col)

    # Shared whitewashed trunk + red ring meshes
    bm_w = bmesh.new()
    bmesh.ops.create_cone(bm_w, cap_ends=True, cap_tris=False, segments=8, radius1=0.22, radius2=0.18, depth=1.15)
    m_white_mesh = bpy.data.meshes.new('TrunkWhiteMesh')
    bm_w.to_mesh(m_white_mesh)
    bm_w.free()
    mat_w = bpy.data.materials.new('Mat_TreeWhitewash')
    mat_w.use_nodes = True
    mat_w.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value = (0.91, 0.92, 0.90, 1.0)
    mat_w.node_tree.nodes.get('Principled BSDF').inputs['Roughness'].default_value = 0.92
    m_white_mesh.materials.append(mat_w)

    bm_r = bmesh.new()
    bmesh.ops.create_cone(bm_r, cap_ends=True, cap_tris=False, segments=8, radius1=0.186, radius2=0.186, depth=0.095)
    m_red_mesh = bpy.data.meshes.new('TrunkRedMesh')
    bm_r.to_mesh(m_red_mesh)
    bm_r.free()
    mat_r = bpy.data.materials.new('Mat_TreeRedRing')
    mat_r.use_nodes = True
    mat_r.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value = (0.72, 0.14, 0.14, 1.0)
    mat_r.node_tree.nodes.get('Principled BSDF').inputs['Roughness'].default_value = 0.80
    m_red_mesh.materials.append(mat_r)

    for i, td in enumerate(trees_data):
        tx, tz, th, tr = float(td[0]), float(td[1]), float(td[2]), float(td[3])
        bx, by = tx, -tz
        rot_z = (i * 2.39996) % (2.0 * math.pi)
        sc_xy = tr * 2.05
        sc_z = th + tr * 0.82
        for pi, pm in enumerate(tree_meshes):
            ob = bpy.data.objects.new(f'Tree_{i}_{pi}', pm)
            ob.location = (bx, by, -0.05)
            ob.rotation_euler = (0.0, 0.0, rot_z)
            ob.scale = (sc_xy, sc_xy, sc_z)
            tree_col.objects.link(ob)

        w_sc = max(0.85, min(1.25, tr / 3.4))
        ob_w = bpy.data.objects.new(f'TrunkW_{i}', m_white_mesh)
        ob_w.location = (bx, by, 0.575)
        ob_w.scale = (w_sc, w_sc, 1.0)
        tree_col.objects.link(ob_w)

        ob_r = bpy.data.objects.new(f'TrunkR_{i}', m_red_mesh)
        ob_r.location = (bx, by, 1.18)
        ob_r.scale = (w_sc, w_sc, 1.0)
        tree_col.objects.link(ob_r)

    print(f'Instanced {len(trees_data)} real 3D scanned trees + whitewashed trunks into Cycles scene.')


def add_aerial_cameras_to_blend(scene):
    """Attach all 21 tracked aerial cameras (5,143 frames at 60fps) into the saved .blend file."""
    tracks_path = DATA_R2 / '航拍相机.json'
    if not tracks_path.is_file():
        return
    seq = json.loads(tracks_path.read_text(encoding='utf8'))
    C = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))
    D = Matrix(((1, 0, 0), (0, -1, 0), (0, 0, -1)))
    cams = bpy.data.collections.new('Aerial_Cameras_21_Shots')
    scene.collection.children.link(cams)
    scene.render.fps = 60
    base = 1
    last = 1
    for k, part in enumerate(seq):
        last = base - 1
        for sh in part:
            name = f"V{k+1}_{sh['pts'][0]:05.2f}_{sh['label']}"
            data = bpy.data.cameras.new(name)
            obj = bpy.data.objects.new(name, data)
            cams.objects.link(obj)
            obj.rotation_mode = 'QUATERNION'
            data.sensor_width = 36.0
            data.sensor_fit = 'HORIZONTAL'
            data.lens = sh['pose'][0][6] * 36.0 / 800.0
            data.clip_start = 0.15
            data.clip_end = 4500.0
            prev = None
            frames = []
            xy = []
            start = base + round(sh['pts'][0] * 60)
            scene.timeline_markers.new(name, frame=start).camera = obj
            for t, q in zip(sh['pts'], sh['pose']):
                w = Vector(q[:3])
                R = Matrix.Identity(3) if w.length < 1e-8 else Matrix.Rotation(w.length, 3, w.normalized())
                X = C @ (-FAC * (R.transposed() @ Vector(q[3:6])))
                rot = (C @ R.transposed() @ D).to_quaternion()
                if prev and prev.dot(rot) < 0:
                    rot.negate()
                prev = rot.copy()
                frames.append(base + round(t * 60))
                xy.append([*X, *rot])
            obj.animation_data_create()
            obj.animation_data.action = bpy.data.actions.new(name)
            for ch in range(7):
                fc = obj.animation_data.action.fcurves.new(
                    data_path=('location' if ch < 3 else 'rotation_quaternion'),
                    index=(ch if ch < 3 else ch - 3),
                )
                fc.keyframe_points.add(len(frames))
                fc.keyframe_points.foreach_set('co', [v for fr, row in zip(frames, xy) for v in (fr, row[ch])])
                for kp in fc.keyframe_points:
                    kp.interpolation = 'LINEAR'
                fc.update()
            last = frames[-1]
        base = last + 1 + (1 if k == 0 else 0)
    scene.frame_start = 1
    scene.frame_end = last
    print(f'Added 21 animated aerial cameras ({last} timeline frames @ 60fps) to .blend.')


def export_scanned_tree_glb():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    part_meshes = build_tree_template_meshes()
    if not part_meshes:
        return
    for idx, mesh in enumerate(part_meshes):
        obj = bpy.data.objects.new(f'TreePart_{idx}', mesh)
        scene.collection.objects.link(obj)

    out_tree = OUT / 'campus_tree_hq.glb'
    export_glb_safe(out_tree)
    print(f'Exported normalized optimized scanned tree: {out_tree} ({out_tree.stat().st_size / 1024:.1f} KB)')


def setup_overcast_cycles_world(scene):
    scene.render.engine = 'CYCLES'
    scene.cycles.device = 'CPU'
    scene.cycles.samples = 36
    scene.cycles.use_denoising = True
    scene.cycles.denoiser = 'OPENIMAGEDENOISE'
    scene.cycles.max_bounces = 6
    scene.cycles.diffuse_bounces = 3
    scene.cycles.glossy_bounces = 2

    vts = [i.identifier for i in scene.view_settings.bl_rna.properties['view_transform'].enum_items]
    scene.view_settings.view_transform = 'AgX' if 'AgX' in vts else 'Filmic'
    scene.view_settings.exposure = -0.15

    world = bpy.data.worlds.new('Languang_Overcast_Sky')
    scene.world = world
    world.use_nodes = True
    nt = world.node_tree
    nt.nodes.clear()
    out = nt.nodes.new('ShaderNodeOutputWorld')
    bg = nt.nodes.new('ShaderNodeBackground')
    bg.inputs['Strength'].default_value = 0.85

    hdr_path = TEX_WORK / 'sky.hdr'
    if hdr_path.is_file():
        env = nt.nodes.new('ShaderNodeTexEnvironment')
        env.image = bpy.data.images.load(str(hdr_path), check_existing=True)
        hsv = nt.nodes.new('ShaderNodeHueSaturation')
        hsv.inputs['Saturation'].default_value = 0.38
        hsv.inputs['Value'].default_value = 0.90
        nt.links.new(env.outputs['Color'], hsv.inputs['Color'])
        nt.links.new(hsv.outputs['Color'], bg.inputs['Color'])
    else:
        bg.inputs['Color'].default_value = (0.72, 0.76, 0.80, 1.0)
    nt.links.new(bg.outputs['Background'], out.inputs['Surface'])

    bpy.ops.object.light_add(type='SUN', location=(-180, -200, 320))
    sun = bpy.context.active_object
    sun.name = 'Overcast_Sun'
    sun.data.energy = 1.65
    sun.data.color = (1.0, 0.97, 0.93)
    sun.data.angle = math.radians(9.5)
    sun.rotation_euler = (math.radians(42), math.radians(-18), math.radians(32))


def render_aerial_verification_shots(scene):
    scene.render.resolution_x = 1280
    scene.render.resolution_y = 720
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = 'JPEG'
    scene.render.image_settings.quality = 92

    cam_data = bpy.data.cameras.new('VerifyCam')
    cam_obj = bpy.data.objects.new('VerifyCam', cam_data)
    scene.collection.objects.link(cam_obj)
    scene.camera = cam_obj
    cam_data.clip_start = 0.15
    cam_data.clip_end = 4000.0
    cam_data.sensor_width = 36.0
    cam_data.sensor_fit = 'HORIZONTAL'

    C = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))
    D = Matrix(((1, 0, 0), (0, -1, 0), (0, 0, -1)))

    for idx, v in enumerate(CAMERAS['views']):
        R = Matrix(v['rot'])
        t = Vector(v['t'])
        cam_pos = C @ (-FAC * (R.transposed() @ t))
        cam_rot = (C @ R.transposed() @ D).to_quaternion()
        cam_obj.location = cam_pos
        cam_obj.rotation_mode = 'QUATERNION'
        cam_obj.rotation_quaternion = cam_rot
        cam_data.lens = v['f'] * 36.0 / 1280.0

        out_jpg = OUT / f'cycles_v{idx + 1}_aligned.jpg'
        scene.render.filepath = str(out_jpg)
        bpy.ops.render.render(write_still=True)
        print(f'Rendered Cycles aerial verification shot: {out_jpg}')

    cam_obj.rotation_mode = 'XYZ'
    eye = px_to_blender(764, 1.70 / FAC, 842)
    target = px_to_blender(782, 11.5 / FAC, 645)
    cam_obj.location = eye
    cam_obj.rotation_euler = (target - eye).to_track_quat('-Z', 'Y').to_euler()
    cam_data.lens = 28.0
    out_plaza = OUT / 'cycles_ground_plaza.jpg'
    scene.render.filepath = str(out_plaza)
    bpy.ops.render.render(write_still=True)
    print(f'Rendered Cycles ground plaza shot: {out_plaza}')


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = 'METRIC'

    r2_glb = PAYLOAD / 'languang-r2.glb'
    bpy.ops.import_scene.gltf(filepath=str(r2_glb))

    # STRICT CAMPUS-ONLY SUBJECT: remove X (off-campus fake blocks) and V (sphere-crown trees)
    removed = 0
    for obj in list(scene.objects):
        top = obj
        while top.parent is not None:
            top = top.parent
        key = top.name.split('.')[0]
        if key in ('X', 'V') or obj.name.split('.')[0] in ('X', 'V'):
            bpy.data.objects.remove(obj, do_unlink=True)
            removed += 1
    print(f'Removed off-campus (X) and sphere-tree (V) objects: {removed}')

    mat_tile = {}
    for mat in list(bpy.data.materials):
        if mat.users == 0:
            continue
        mat_tile[mat.name] = build_realistic_material(mat)

    for obj in list(scene.objects):
        if obj.type != 'MESH':
            continue
        tile = 2.6
        if obj.data.materials and obj.data.materials[0]:
            tile = mat_tile.get(obj.data.materials[0].name, 2.6)
        apply_metric_box_uv(obj, tile_m=tile)

    detail_col = bpy.data.collections.new('Campus_RealPhoto_Details')
    scene.collection.children.link(detail_col)
    add_real_campus_details(detail_col)

    out_glb = OUT / 'campus_hq.glb'
    export_glb_safe(out_glb)
    print(f'Exported campus-only HQ GLB: {out_glb} ({out_glb.stat().st_size / 1024 / 1024:.2f} MB)')

    # Populate all 698 lush 3D scanned trees + subtle distant horizon apron for Cycles verification
    tree_meshes = build_tree_template_meshes()
    populate_campus_trees_in_cycles(scene, tree_meshes)

    bpy.ops.mesh.primitive_plane_add(size=3600.0, location=(0.0, 0.0, -0.35))
    apron = bpy.context.active_object
    apron.name = 'Horizon_Ground_Apron'
    amat = bpy.data.materials.new('Mat_HorizonApron')
    amat.use_nodes = True
    absdf = amat.node_tree.nodes.get('Principled BSDF')
    absdf.inputs['Base Color'].default_value = (0.36, 0.39, 0.34, 1.0)
    absdf.inputs['Roughness'].default_value = 0.96
    apron.data.materials.append(amat)

    # IMPORTANT: render all 4 verification shots BEFORE adding timeline camera markers
    # (timeline camera markers override scene.camera during bpy.ops.render.render()!)
    setup_overcast_cycles_world(scene)
    render_aerial_verification_shots(scene)

    add_aerial_cameras_to_blend(scene)

    blend_out = OUT / 'languang_campus_hq_v3.blend'
    bpy.ops.wm.save_as_mainfile(filepath=str(blend_out), compress=True)
    print(f'Saved HQ Blend: {blend_out} ({blend_out.stat().st_size / 1024 / 1024:.2f} MB)')

    export_scanned_tree_glb()


if __name__ == '__main__':
    main()
