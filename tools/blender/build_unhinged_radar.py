"""Build the reusable radome source and export its world-scale game model.

Run from the Godot project root with Blender --background --python <this file>.
"""

from pathlib import Path

import bpy


OUTPUT = Path.cwd() / 'assets/island/infill'
SOURCE = Path(__file__).parent / 'sources/unhinged_radome.blend'


def matte(name, rgba, roughness):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    shader = material.node_tree.nodes.get('Principled BSDF')
    shader.inputs['Base Color'].default_value = rgba
    shader.inputs['Roughness'].default_value = roughness
    return material


bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)
body = matte('Warm white ceramic composite', (0.83, 0.83, 0.78, 1.0), 0.87)
seams = matte('Recessed panel gaskets', (0.64, 0.66, 0.64, 1.0), 0.93)
steel = matte('Powder-coated steel collar', (0.28, 0.35, 0.36, 1.0), 0.84)

bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=1, location=(0, 0, 2.67))
dome = bpy.context.object
dome.name = 'Radome • ceramic geodesic panels'
dome.scale = (3.3, 3.3, 2.73)
bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
dome.data.materials.append(body)
for face in dome.data.polygons:
    face.use_smooth = True

gaskets = dome.copy()
gaskets.data = dome.data.copy()
dome.users_collection[0].objects.link(gaskets)
gaskets.name = 'Radome • service seams'
gaskets.data.materials.clear()
gaskets.data.materials.append(seams)
wire = gaskets.modifiers.new('Narrow panel seams', 'WIREFRAME')
wire.thickness = 0.016
wire.offset = 0.28

bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=1.47, depth=0.25, location=(0, 0, 0.125))
foot = bpy.context.object
foot.name = 'Radome • base collar'
foot.data.materials.append(steel)
bevel = foot.modifiers.new('Rounded edge', 'BEVEL')
bevel.width = 0.07
bevel.segments = 2
foot.modifiers.new('Weighted normals', 'WEIGHTED_NORMAL')
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(SOURCE))
bpy.ops.export_scene.gltf(filepath=str(OUTPUT / 'radar.glb'), export_format='GLB', export_apply=True)
