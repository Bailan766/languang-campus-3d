"""Shared procedural broadleaf template for Cycles and the normalized tree GLB."""

import json
import math

import bpy

from campus_tree_geometry import build_geometry


def _material(name, color, texture=None, *, leaves=False, cutout=None):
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
            alpha = image.outputs['Alpha']
            if cutout is not None:
                # Blender 4.2's glTF exporter reads a math node, not blend_method.
                mask = nodes.new('ShaderNodeMath')
                mask.operation = 'GREATER_THAN'
                mask.inputs[1].default_value = cutout
                links.new(alpha, mask.inputs[0])
                alpha = mask.outputs[0]
            links.new(alpha, bsdf.inputs['Alpha'])
            if hasattr(mat, 'blend_method'):
                mat.blend_method = 'CLIP'
            if hasattr(mat, 'alpha_threshold'):
                mat.alpha_threshold = 0.42 if cutout is None else cutout
    return mat


def build_tree_template_meshes(tex_work, load_img):
    materials = (
        (_material('Tree_Bark', (.156, .105, .069)),
         _material('Tree_Whitewash', (.42, .406, .356)),
         _material('Tree_RedBand', (.245, .053, .036))),
        (_material('Tree_Leaves', (.11, .22, .05), load_img(tex_work / 'tex' / 'canopy.png'),
                   leaves=True, cutout=.40),),
        (_material('Tree_Branches', (.137, .097, .061)),),
    )
    names = ('TreePart_0_Fork', 'TreePart_1_Botanical', 'TreePart_2_Twigs')
    parts = []
    for name, mats, data in zip(names, materials, build_geometry()):
        mesh = bpy.data.meshes.new(name)
        for mat in mats:
            mesh.materials.append(mat)
        mesh.from_pydata(data.points, [], data.faces)
        mesh.polygons.foreach_set('material_index', data.slots)
        uv_layer = mesh.uv_layers.new(name='UVMap')
        for corner, uv in zip(uv_layer.data, data.uvs):
            corner.uv = uv
        if data.colors:
            tint = mesh.color_attributes.new(name='CrownLight', type='BYTE_COLOR', domain='POINT')
            for v, rgba in zip(tint.data, data.colors):
                v.color = rgba
            mesh.color_attributes.active_color = tint
        for poly in mesh.polygons:
            poly.use_smooth = True
        mesh.update()
        parts.append(mesh)
    return parts


def _cycles_bark(mat, strength):
    # UVs follow each curved limb. Keep procedural nodes out of the glTF export.
    tree = mat.node_tree
    nodes, link = tree.nodes, tree.links.new
    bsdf = nodes.get('Principled BSDF')
    mapping = nodes.new('ShaderNodeMapping')
    mapping.inputs['Scale'].default_value = (8, 1.2, 1)
    link(nodes.new('ShaderNodeTexCoord').outputs['UV'], mapping.inputs['Vector'])
    noise = nodes.new('ShaderNodeTexNoise')
    noise.inputs['Scale'].default_value = 3.5
    noise.inputs['Detail'].default_value = 3
    link(mapping.outputs['Vector'], noise.inputs['Vector'])
    bump = nodes.new('ShaderNodeBump')
    bump.inputs['Strength'].default_value = strength
    bump.inputs['Distance'].default_value = .018
    link(noise.outputs['Fac'], bump.inputs['Height'])
    link(bump.outputs['Normal'], bsdf.inputs['Normal'])


# Mirror the same deterministic summer palette and local width variation in Godot.
SUMMER = ((0.87, 0.96, 0.81), (0.73, 0.85, 0.76), (1.0, 0.95, 0.72), (0.84, 0.89, 0.76))


def populate_campus_trees_in_cycles(scene, tree_meshes, repo):
    records = json.loads((repo / 'walk-src' / 'r2-trees-data.json').read_text(encoding='utf8'))
    collection = bpy.data.collections.new('Campus_Trees_698')
    scene.collection.children.link(collection)
    _cycles_bark(tree_meshes[0].materials[0], .48)
    _cycles_bark(tree_meshes[0].materials[1], .19)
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
        width = radius * (2.16 if avenue else 1.72)
        aspect = 0.90 + ((i * 37) % 21) * 0.01
        for part, mesh in enumerate(tree_meshes):
            obj = bpy.data.objects.new(f'Tree_{i}_{part}', mesh)
            obj.location = (tx, -tz, -0.05)
            obj.rotation_euler.z = (i * 2.39996) % math.tau
            obj.scale = (width * aspect, width, (height + radius * 0.82) * (1.40 if avenue else 1.06))
            if mesh == leaves:
                obj.color = (*SUMMER[i % len(SUMMER)], 1.0)
            collection.objects.link(obj)
    print(f'Instanced {len(records)} R2 trees from the exported template geometry.')
