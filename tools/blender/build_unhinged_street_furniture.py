"""Build the shared street furniture for UNHINGED with Blender Python.

From the Godot project root: blender --background --python tools/blender/build_unhinged_street_furniture.py
The collections in the source file are named after the exported GLBs.
"""

from pathlib import Path

import bpy
from mathutils import Vector


OUT = Path.cwd() / 'assets/island/street_furniture'
SOURCE = Path(__file__).parent / 'sources/unhinged_street_furniture.blend'
OUT.mkdir(parents=True, exist_ok=True)


def material(name, hex_code, metallic=0.0):
    rgb = [int(hex_code[i:i+2], 16) / 255 for i in (0, 2, 4)]
    linear = tuple(c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4 for c in rgb)
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*linear, 1)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get('Principled BSDF')
    shader.inputs['Base Color'].default_value = (*linear, 1)
    shader.inputs['Roughness'].default_value = .83
    shader.inputs['Metallic'].default_value = metallic
    return mat


def block(name, x, y, z, width, length, height, paint, rounding=.024):
    bpy.ops.mesh.primitive_cube_add(size=1, location=(x, y, z))
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = (width, length, height)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(paint)
    bevel = obj.modifiers.new('Softened edges', 'BEVEL')
    bevel.width = rounding
    bevel.segments = 2
    obj.modifiers.new('Weighted normals', 'WEIGHTED_NORMAL')
    return obj


def pipe(name, start, end, radius, paint):
    delta = Vector(end) - Vector(start)
    bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=radius, depth=delta.length,
                                      location=Vector(start) + delta * .5)
    obj = bpy.context.object
    obj.name = name
    obj.rotation_mode = 'QUATERNION'
    obj.rotation_quaternion = delta.to_track_quat('Z', 'Y')
    obj.data.materials.append(paint)
    return obj


def group(name, builder):
    objects = set(bpy.data.objects)
    builder()
    model = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(model)
    for obj in bpy.data.objects:
        if obj in objects:
            continue
        for original in list(obj.users_collection):
            original.objects.unlink(obj)
        model.objects.link(obj)
    return model


bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)
steel = material('Graphite powder coat', '43565b', .11)
cream = material('Warm enamel', 'd5c6a9')
wood = material('Oiled timber', '9c7253')
brick = material('Terracotta paint', 'a65345')
teal = material('Petrol blue enamel', '407779')
butter = material('Safety yellow', 'dbab52')
grass = material('Dull olive green', '6b8058')
concrete = material('Poured concrete', '9e9a8b')
paper = material('Off-white signage', 'e7dcba')


def shelter():
    for x in (-1.30, 1.30):
        block('Square steel post', x, .48, 1.16, .075, .085, 2.32, steel)
        block('Foot plate', x, .48, .047, .22, .21, .094, concrete)
    block('Canopy fascia', 0, -.06, 2.31, 2.88, 1.36, .17, teal)
    block('Cream roof', 0, -.06, 2.42, 2.67, 1.19, .095, cream)
    block('Stop header', -.74, -.72, 2.28, 1.2, .043, .115, paper)
    block('Service inset', 1.04, .40, 1.48, .46, .10, 1.06, cream)
    for z in (1.42, 1.56, 1.69):
        block('Timetable mark', 1.03, .342, z, .27, .019, .025, teal, .005)
    for z in (.62, .77, .92):
        block('Seat back slat', -.30, .505, z, 1.66, .067, .093, wood)
    for y in (.16, .30, .438):
        block('Seat slat', -.30, y, .49, 1.66, .132, .053, wood)
    for x in (-.99, .38):
        block('Seat foot', x, .38, .25, .085, .20, .5, steel)
    for x, size in ((-.37, 1.63), (.74, .44)):
        block('Lower wind baffle', x, .58, .38, size, .059, .66, teal)


def kiosk():
    block('Rendered kiosk shell', 0, .13, 1.0, 2.3, 1.48, 2.0, cream, .067)
    block('Kiosk plinth', 0, .13, .14, 2.35, 1.51, .28, concrete)
    block('Display recess', -.28, -.622, 1.22, 1.43, .079, 1.02, steel)
    block('Service leaf', .726, -.63, .77, .55, .096, 1.48, teal)
    block('Counter ledge', -.31, -.752, .76, 1.55, .37, .13, wood)
    for row in range(3):
        for col in range(4):
            color = (paper, brick, butter, teal)[(col + row) % 4]
            block('Printed rack panel', -.76 + col * .31, -.679, .93 + row * .235, .21, .035, .168, color)
    for i in range(11):
        awning = block('Canvas stripe', (i-5)*.216, -.66, 1.94, .214, .83, .067, brick if i % 2 else cream, .012)
        awning.rotation_euler.x = .18
    block('Raised roof cap', 0, .16, 2.09, 2.47, 1.58, .19, teal)


def parklet():
    for side in (-1, 1):
        block('Cast planter wall', side * 1.15, .12, .29, .68, .69, .58, concrete, .045)
        block('Planter lip', side * 1.15, .12, .56, .74, .75, .102, cream)
        block('Square planted bed', side * 1.15, .12, .632, .59, .54, .086, grass)
        block('Cast bench support', side * .53, .13, .24, .12, .58, .46, concrete)
    for i in range(4):
        block('Timber seat slat', 0, -.20 + i * .125, .49, 1.54, .114, .076, wood)
    for z in (.66, .78, .90):
        block('Timber backrest slat', 0, .205, z, 1.54, .08, .094, wood)


def utility():
    for x, w, height, color in ((-.33, .85, 1.11, teal), (.61, .69, .78, steel)):
        block('Cabinet foot', x, .06, .076, w+.16, .70, .152, concrete)
        block('Cabinet housing', x, .06, .15+height*.5, w, .54, height, color, .038)
        block('Inset door', x, -.232, .13+height*.51, w-.12, .058, height-.16, color)
        block('Metal handle', x+w*.24, -.282, .29+height*.56, .08, .07, .16, steel)
        block('Warning plate', x-.08, -.268, .30+height*.53, .18, .026, .18, butter)
        for z in (.35, .43, .51):
            block('Vent slot', x, -.274, z, w*.58, .028, .028, steel, .008)


def rack():
    for x in (-.75, 0, .75):
        pipe('Bike rack left upright', (x-.22, 0, .05), (x-.22, 0, .66), .055, steel)
        pipe('Bike rack right upright', (x+.22, 0, .05), (x+.22, 0, .66), .055, steel)
        pipe('Bike rack crossbar', (x-.22, 0, .66), (x+.22, 0, .66), .055, steel)
        block('Foot plate', x, 0, .04, .57, .25, .08, concrete)
    block('Local recycling bin', 1.34, .05, .43, .46, .51, .86, teal)
    block('Bin cap', 1.34, .05, .88, .53, .56, .10, steel)
    block('Bin slot', 1.34, -.212, .76, .27, .028, .075, steel)


def trail_board():
    for x in (-.82, .82):
        block('Trail post', x, .08, .97, .15, .19, 1.94, wood)
    block('Board frame', 0, -.014, 1.29, 1.90, .14, .96, wood)
    block('Map insert', 0, -.10, 1.29, 1.58, .035, .74, cream)
    block('Green index key', -.42, -.124, 1.29, .48, .014, .51, grass)
    for z in (1.11, 1.29, 1.46):
        block('Route index line', .30, -.125, z, .43, .014, .072, teal)
    roof = block('Rain cap', 0, .01, 1.87, 2.04, .43, .119, steel)
    roof.rotation_euler.x = -.14


def rail():
    for x in (-1.33, 1.33):
        block('Galvanized support', x, .04, .33, .15, .17, .66, steel)
        block('Anchor base', x, .04, .047, .31, .34, .094, concrete)
    block('Upper timber rail', 0, -.025, .60, 3.13, .19, .18, wood)
    block('Lower steel rail', 0, -.04, .35, 2.94, .135, .12, steel)
    for x in (-1.12, 1.12):
        block('Reflector', x, -.14, .61, .19, .037, .115, butter)


def pickup_point():
    for x, color, h in ((-.26, brick, .98), (.39, teal, .78)):
        block('Local mail box', x, .03, h*.5, .47, .44, h, color, .047)
        block('Mail slot cover', x, -.206, h*.79, .29, .057, .098, steel)
        block('Address plate', x, -.213, h*.60, .23, .022, .095, cream)
    block('Cast base', 0, .03, .038, 1.46, .58, .077, concrete)


collections = [group(name, builder) for name, builder in {
    'shelter': shelter, 'kiosk': kiosk, 'parklet': parklet, 'utility': utility,
    'rack': rack, 'trail_board': trail_board, 'rail': rail, 'pickup_point': pickup_point,
}.items()]
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(SOURCE))
# Bake the solid palette into vertex colours for one material and one mesh per prop.
# The editable file above keeps the original parts and materials.
vertex_material = material('UNHINGED vertex palette', 'ffffff')
vertex_shader = vertex_material.node_tree.nodes.get('Principled BSDF')
vertex_color = vertex_material.node_tree.nodes.new('ShaderNodeVertexColor')
vertex_color.layer_name = 'Palette'
vertex_material.node_tree.links.new(vertex_color.outputs['Color'], vertex_shader.inputs['Base Color'])
for model in collections:
    bpy.ops.object.select_all(action='DESELECT')
    duplicates = []
    for obj in list(model.objects):
        clone = obj.copy()
        clone.data = obj.data.copy()
        bpy.context.scene.collection.objects.link(clone)
        clone.select_set(True)
        bpy.context.view_layer.objects.active = clone
        for modifier in list(clone.modifiers):
            bpy.ops.object.modifier_apply(modifier=modifier.name)
        duplicates.append(clone)
    bpy.context.view_layer.objects.active = duplicates[0]
    bpy.ops.object.join()
    baked = bpy.context.object
    baked.name = model.name
    mesh = baked.data
    colors = mesh.color_attributes.new(name='Palette', type='BYTE_COLOR', domain='CORNER')
    for face in mesh.polygons:
        paint = tuple(mesh.materials[face.material_index].diffuse_color)
        for loop_index in face.loop_indices:
            colors.data[loop_index].color = paint
        face.material_index = 0
    mesh.materials.clear()
    mesh.materials.append(vertex_material)
    bpy.ops.export_scene.gltf(filepath=str(OUT / (model.name+'.glb')), export_format='GLB',
                              use_selection=True, export_apply=True)
    bpy.data.objects.remove(baked, do_unlink=True)
