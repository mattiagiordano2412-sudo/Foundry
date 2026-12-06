"""Build the reused exterior meshes for Foundry. Run with Blender in background."""
from math import cos, sin
from pathlib import Path
import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
TARGET = ROOT / "assets/environment/world_art/exterior-kit.glb"


def crown(name, lobes, segments, rings):
    # The original foot and spread stay fixed so the placement audits
    # still describe the tree. Overlap the lobes to avoid floating spheres.
    pieces = []
    for index, (center, radii, twist) in enumerate(lobes):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=rings,
                                            location=(center[0], -center[2], center[1]))
        orb = bpy.context.object
        orb.scale = (radii[0], radii[2], radii[1])
        orb.rotation_euler.z = twist
        shade = orb.data.color_attributes.new(name="Lobe", type="FLOAT_COLOR", domain="POINT")
        for vertex in orb.data.vertices:
            grain = .92 + .065 * sin(vertex.co.x * 2.3 + index * 1.17)
            vertex.co.z += .06 * cos(vertex.co.y * 1.9 + index)
            tint = (.81 + .03 * (index % 4) + vertex.co.z * .065) * grain
            shade.data[vertex.index].color = (min(1.0, tint + .08), min(1.0, tint + .095), tint, 1)
        for face in orb.data.polygons:
            face.use_smooth = True
        pieces.append(orb)
    bpy.ops.object.select_all(action="DESELECT")
    for item in pieces:
        item.select_set(True)
    bpy.context.view_layer.objects.active = pieces[0]
    bpy.ops.object.join()
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    obj = bpy.context.object
    transform = obj.location.copy()
    for vertex in obj.data.vertices:
        vertex.co += transform
    obj.location = Vector((0, 0, 0))
    obj.name = name


def reveal():
    # Mitred plaster profile: on the wall, raised shoulder, inner rebate,
    # then glass in the middle. Place the glass from the game material.
    rings = [(0.51, 0.51, -.035), (0.50, 0.50, .155),
             (0.47, 0.47, .235), (0.404, 0.426, .22),
             (0.378, 0.399, .133), (0.378, 0.399, .031)]
    vertices = []
    for x, y, depth in rings:
        vertices.extend((cx, -depth, cy) for cx, cy in [(-x, -y), (x, -y), (x, y), (-x, y)])
    faces = []
    for i in range(len(rings) - 1):
        for j in range(4):
            k = (j + 1) % 4
            faces.append((i*4+j, i*4+k, (i+1)*4+k, (i+1)*4+j))
    mesh = bpy.data.meshes.new("Mitred stone profile")
    mesh.from_pydata(vertices, (), faces)
    mesh.update()
    uv = mesh.uv_layers.new(name="Facade")
    for polygon in mesh.polygons:
        for index in polygon.loop_indices:
            vertex = mesh.vertices[mesh.loops[index].vertex_index]
            uv.data[index].uv = (vertex.co.x + .5, vertex.co.z + .5)
    obj = bpy.data.objects.new("stone_reveal", mesh)
    bpy.context.collection.objects.link(obj)


bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
crown("garden_shrub", [
    ((-.44,.31,.06),(.50,.37,.45),.23), ((.40,.29,.12),(.54,.36,.48),.82),
    ((-.09,.43,-.23),(.62,.44,.49),.42), ((.12,.34,.36),(.48,.40,.37),.18),
], 9, 5)
crown("street_crown", [
    ((-.54,-.22,.16),(.74,.67,.67),.39), ((.55,-.10,.10),(.65,.67,.65),.74),
    ((-.08,.27,-.35),(.77,.78,.70),.15), ((.20,.04,.48),(.70,.71,.64),.25),
    ((-.18,.70,.05),(.58,.58,.55),.81),
], 9, 5)
reveal()
TARGET.parent.mkdir(parents=True, exist_ok=True)
bpy.ops.export_scene.gltf(filepath=str(TARGET),export_format="GLB",
                          export_materials="NONE",export_apply=True)
