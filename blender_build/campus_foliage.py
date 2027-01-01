"""R2 scan-derived tree shared by the normalized GLB and Cycles instances."""

import base64
import json
import math
import random
import struct

import bpy


# Measured on the original island_tree_02 scan. Its crown leans ~22% of the
# canopy span to one side. Keep part of that lean, but centre the avenue trunks.
def _tree_point(point, bounds):
    x, height, depth = point
    h = height / bounds['height']
    blend = max(0.0, min(1.0, (h - 0.13) / 0.36))
    blend = blend * blend * (3.0 - 2.0 * blend)
    width = 0.44 + 0.56 * blend
    x = x / bounds['width'] * width
    y = -depth / bounds['depth'] * width + 0.15 * blend
    # Raise the low fork above the wash. All three parts use the same warp,
    # so the outer twigs and the sampled leaf clusters stay attached.
    z = min(h * 1.4, 0.252 + (h - 0.18) * (0.748 / 0.82))
    if h < 0.04:
        z -= (0.04 - h) * 0.72
    return x, y, z


def _split_at_height(polygon, height):
    """Cut a trunk face at a paint line while interpolating its scanned UVs."""
    lower, upper = [], []
    for i, point in enumerate(polygon):
        previous = polygon[i - 1]
        if (previous[2] < height < point[2]) or (point[2] < height < previous[2]):
            t = (height - previous[2]) / (point[2] - previous[2])
            split = tuple(a + (b - a) * t for a, b in zip(previous, point))
            lower.append(split)
            upper.append(split)
        if point[2] <= height:
            lower.append(point)
        if point[2] >= height:
            upper.append(point)
    return lower, upper


def _wood_geometry(points, uvs, triangles):
    # Unlike a separate cylindrical sleeve, the two paint bands follow the
    # actual bark silhouette. A typical 7 m tree has a 1 m wash and 4 cm rim.
    vertices, faces, slots, lookup = [], [], [], {}
    source = [(*p, u, 1.0 - v) for p, (u, v) in zip(points, uvs)]
    for triangle in triangles:
        white, above = _split_at_height([source[i] for i in triangle], 0.147)
        red, bark = _split_at_height(above, 0.153)
        for polygon, slot in ((white, 1), (red, 2), (bark, 0)):
            if len(polygon) < 3:
                continue
            indices = []
            for vertex in polygon:
                if vertex not in lookup:
                    lookup[vertex] = len(vertices)
                    vertices.append(vertex)
                indices.append(lookup[vertex])
            faces.append(indices)
            slots.append(slot)
    return vertices, faces, slots


def _leaf_geometry(points, triangles):
    # Sample across the original crown with lush feathery clusters and blossoms
    # so canopies feel full, translucent, and conceal blunt branch tips from below.
    rng = random.Random(70419)
    vertices, faces, colors = [], [], []
    for triangle in rng.sample(triangles, min(1550, len(triangles))):
        x, y, z = [sum(points[i][axis] for i in triangle) / 3 for axis in range(3)]
        angle = math.atan2(y, x) + rng.uniform(-1.75, 1.75)
        tilt = rng.uniform(-0.45, 1.28)
        half = rng.uniform(0.028, 0.062)
        cell = rng.choices((0, 1, 2, 3), weights=(31, 23, 25, 21))[0]
        dx, dy = (cell % 2) * .5, (.5 if cell < 2 else 0.)
        if cell == 2:
            tilt = rng.uniform(-.15, .72)
            half *= 1.12
        ca, sa = math.cos(angle), math.sin(angle)
        rise = math.cos(tilt) * half * 1.10
        lean = math.sin(tilt) * half * 1.10
        start = len(vertices)
        for side, tip in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            vertices.append((x - side * sa * half + tip * ca * lean,
                             y + side * ca * half + tip * sa * lean,
                             z + tip * rise, dx + .25 + side * .246, dy + .25 + tip * .246))
        faces.append((start, start + 1, start + 2, start + 3))
        light = min(1.0, 0.72 + 0.34 * z + rng.uniform(-0.07, 0.11))
        colors.extend([(light * rng.uniform(0.88, 1.0), light, light * 0.92, 1.0)] * 4)
    return vertices, faces, colors


def _material(name, color, texture=None, *, leaves=False):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.use_backface_culling = not leaves
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    bsdf = nodes.get('Principled BSDF')
    bsdf.inputs['Base Color'].default_value = (*color, 1.0)
    bsdf.inputs['Roughness'].default_value = 0.71 if leaves else 0.91
    if texture:
        image = nodes.new('ShaderNodeTexImage')
        image.image = texture
        links.new(image.outputs['Color'], bsdf.inputs['Base Color'])
        if leaves:
            links.new(image.outputs['Alpha'], bsdf.inputs['Alpha'])
            if hasattr(mat, 'blend_method'):
                mat.blend_method = 'CLIP'
            if hasattr(mat, 'alpha_threshold'):
                mat.alpha_threshold = 0.42
    return mat


def build_tree_template_meshes(tex_work, load_img):
    scan = json.loads((tex_work / 'tree_lod.json').read_text(encoding='utf8'))
    tex = tex_work / 'tex'
    materials = [
        _material('Tree_Bark', (0.13, 0.08, 0.05), load_img(tex / 'tree_trunk.png')),
        _material('Tree_Leaves', (0.11, 0.22, 0.05), load_img(tex / 'canopy.png'), leaves=True),
        _material('Tree_Branches', (0.16, 0.11, 0.07), load_img(tex / 'tree_branches.png')),
    ]
    parts = []
    for part in scan['lods'][0]['meshes']:
        slot = part['material']
        points = [_tree_point(p, scan['bounds']) for p in struct.iter_unpack('<fff', base64.b64decode(part['position']))]
        triangles = list(struct.iter_unpack('<III', base64.b64decode(part['indices'])))
        mesh = bpy.data.meshes.new(('TreePart_0_Fork', 'TreePart_1_Botanical', 'TreePart_2_Twigs')[slot])
        mesh.materials.append(materials[slot])
        if slot == 1:
            vertices, faces, colors = _leaf_geometry(points, triangles)
        else:
            uvs = list(struct.iter_unpack('<ff', base64.b64decode(part['uv'])))
            if slot == 0:
                vertices, faces, slots = _wood_geometry(points, uvs, triangles)
                mesh.materials.append(_material('Tree_Whitewash', (0.37, 0.36, 0.31)))
                mesh.materials.append(_material('Tree_RedBand', (0.30, 0.037, 0.024)))
            else:
                vertices = [(*p, u, 1.0 - v) for p, (u, v) in zip(points, uvs)]
                faces = triangles
        mesh.from_pydata([p[:3] for p in vertices], [], faces)
        if slot == 2:
            mesh.validate(verbose=False)
        uv_layer = mesh.uv_layers.new(name='UVMap')
        for loop in mesh.loops:
            uv_layer.data[loop.index].uv = vertices[loop.vertex_index][3:]
        if slot == 0:
            mesh.polygons.foreach_set('material_index', slots)
        if slot == 1:
            tint = mesh.color_attributes.new(name='CrownLight', type='BYTE_COLOR', domain='POINT')
            for v, rgba in zip(tint.data, colors):
                v.color = rgba
            mesh.color_attributes.active_color = tint
            for poly in mesh.polygons:
                poly.use_smooth = True
        else:
            for poly in mesh.polygons:
                poly.use_smooth = True
        mesh.update()
        parts.append(mesh)
    return parts


# Mirror the same deterministic summer palette and local width variation in Godot.
SUMMER = ((0.84, 0.97, 0.79), (0.74, 0.86, 0.83), (1.0, 0.95, 0.71), (0.85, 0.88, 0.78))


def populate_campus_trees_in_cycles(scene, tree_meshes, repo):
    records = json.loads((repo / 'walk-src' / 'r2-trees-data.json').read_text(encoding='utf8'))
    collection = bpy.data.collections.new('Campus_Trees_698')
    scene.collection.children.link(collection)
    # Object Info mirrors the per-instance MultiMesh colour. The GLB is built
    # from a fresh template later, so it keeps an ordinary glTF texture binding.
    leaves = next(m for m in tree_meshes if m.materials[0].name.startswith('Tree_Leaves'))
    nt = leaves.materials[0].node_tree
    base = nt.nodes.get('Principled BSDF').inputs['Base Color']
    previous = base.links[0].from_socket
    light = nt.nodes.new('ShaderNodeVertexColor')
    light.layer_name = 'CrownLight'
    for tint in (light, nt.nodes.new('ShaderNodeObjectInfo')):
        multiply = nt.nodes.new('ShaderNodeMixRGB')
        multiply.blend_type = 'MULTIPLY'
        multiply.inputs[0].default_value = 1.0
        nt.links.new(previous, multiply.inputs[1])
        nt.links.new(tint.outputs['Color'], multiply.inputs[2])
        previous = multiply.outputs[0]
    nt.links.new(previous, base)
    for i, (tx, tz, height, radius) in enumerate(records):
        avenue = abs(abs(tz - 144.7) - 11.55) < 0.2
        width = radius * (3.78 if avenue else 2.24)
        aspect = 0.87 + ((i * 37) % 23) * 0.01
        for part, mesh in enumerate(tree_meshes):
            obj = bpy.data.objects.new(f'Tree_{i}_{part}', mesh)
            obj.location = (tx, -tz, -0.05)
            obj.rotation_euler.z = (i * 2.39996) % math.tau
            obj.scale = (width * aspect, width, (height + radius * 0.82) * (1.58 if avenue else 1.06))
            if mesh == leaves:
                obj.color = (*SUMMER[i % len(SUMMER)], 1.0)
            collection.objects.link(obj)
    print(f'Instanced {len(records)} R2 trees from the exported template geometry.')
